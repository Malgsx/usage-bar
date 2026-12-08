import Foundation
import Combine
import CoreServices

/// Watches `~/.t3/caches` via macOS FSEvents so both atomic renames (T3 Code's
/// `writeFileStringAtomically`) and in-place writes trigger reloads well within 1 second,
/// even if the directory is created or recreated after launch.
private final class CacheDirectoryWatcher: @unchecked Sendable {
    private let targetDir: URL
    private let watchedFilenames: Set<String>
    private let onChange: @Sendable () -> Void
    private let queue = DispatchQueue(label: "dev.maljch.usagebar.fsevents", qos: .utility)
    private let stateLock = NSLock()
    private var stream: FSEventStreamRef?
    private var watchedPath: String?
    private var watchingTarget = false

    init(directory: URL, filenames: Set<String>, onChange: @escaping @Sendable () -> Void) {
        self.targetDir = directory
        self.watchedFilenames = filenames
        self.onChange = onChange
    }

    var isWatchingTarget: Bool {
        stateLock.withLock { watchingTarget && stream != nil }
    }

    /// Starts (or upgrades) the FSEvents stream. If `~/.t3/caches` does not exist yet,
    /// watches `~/.t3` if present so we attach as soon as `caches` is created; if neither
    /// exists yet, waits for `ensureStarted()` to be called by the periodic fallback poll.
    func ensureStarted() {
        let fm = FileManager.default
        let targetPath = targetDir.resolvingSymlinksInPath().path
        let parentPath = targetDir.deletingLastPathComponent().resolvingSymlinksInPath().path

        let desiredPath: String?
        let desiredWatchingTarget: Bool
        if fm.fileExists(atPath: targetPath) {
            desiredPath = targetPath
            desiredWatchingTarget = true
        } else if fm.fileExists(atPath: parentPath) {
            desiredPath = parentPath
            desiredWatchingTarget = false
        } else {
            desiredPath = nil
            desiredWatchingTarget = false
        }

        let alreadyMatching: Bool = stateLock.withLock {
            stream != nil && watchedPath == desiredPath && watchingTarget == desiredWatchingTarget
        }
        if alreadyMatching { return }

        guard let pathToWatch = desiredPath else {
            stop()
            return
        }
        start(on: pathToWatch, watchingTarget: desiredWatchingTarget)
    }

    func restart() {
        stop()
        ensureStarted()
    }

    private func start(on pathToWatch: String, watchingTarget: Bool) {
        stop()
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )
        let pathsToWatch = [pathToWatch] as CFArray
        let flags = FSEventStreamCreateFlags(
            kFSEventStreamCreateFlagFileEvents
                | kFSEventStreamCreateFlagNoDefer
                | kFSEventStreamCreateFlagUseCFTypes
                | kFSEventStreamCreateFlagIgnoreSelf
        )

        let callback: FSEventStreamCallback = { _, info, numEvents, eventPaths, eventFlags, _ in
            guard let info else { return }
            let watcher = Unmanaged<CacheDirectoryWatcher>.fromOpaque(info).takeUnretainedValue()
            watcher.handleEvents(
                count: numEvents,
                eventPaths: eventPaths,
                eventFlags: eventFlags
            )
        }

        guard let created = FSEventStreamCreate(
            kCFAllocatorDefault,
            callback,
            &context,
            pathsToWatch,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.15,
            flags
        ) else {
            return
        }

        FSEventStreamSetDispatchQueue(created, queue)
        FSEventStreamStart(created)
        stateLock.withLock {
            self.stream = created
            self.watchedPath = pathToWatch
            self.watchingTarget = watchingTarget
        }
    }

    func stop() {
        let current: FSEventStreamRef? = stateLock.withLock {
            let s = stream
            stream = nil
            watchedPath = nil
            watchingTarget = false
            return s
        }
        guard let current else { return }
        FSEventStreamStop(current)
        FSEventStreamInvalidate(current)
        FSEventStreamRelease(current)
    }

    deinit {
        stop()
    }

    private func handleEvents(
        count: Int,
        eventPaths: UnsafeMutableRawPointer,
        eventFlags: UnsafePointer<FSEventStreamEventFlags>
    ) {
        let (currentWatchedPath, currentlyWatchingTarget) = stateLock.withLock {
            (watchedPath, watchingTarget)
        }
        let targetName = targetDir.lastPathComponent

        guard let cfPaths = unsafeBitCast(eventPaths, to: CFArray.self) as? [String] else {
            onChange()
            return
        }

        var relevant = false
        var shouldReconfigure = false

        for i in 0..<min(count, cfPaths.count) {
            let flags = eventFlags[i]
            if (flags & FSEventStreamEventFlags(kFSEventStreamEventFlagRootChanged)) != 0 {
                shouldReconfigure = true
                relevant = true
                break
            }
            if (flags & FSEventStreamEventFlags(kFSEventStreamEventFlagMustScanSubDirs)) != 0 {
                relevant = true
                break
            }
            let eventPath = cfPaths[i]
            let filename = (eventPath as NSString).lastPathComponent
            if !currentlyWatchingTarget {
                if filename == targetName || watchedFilenames.contains(filename) {
                    shouldReconfigure = true
                    relevant = true
                    break
                }
            } else if eventPath == currentWatchedPath || watchedFilenames.contains(filename) {
                relevant = true
                break
            }
        }

        if shouldReconfigure {
            DispatchQueue.main.async { [weak self] in
                self?.restart()
            }
        }
        if relevant {
            onChange()
        }
    }
}

@MainActor
final class UsageStore: ObservableObject {
    private static let selectedProviderKey = "selectedProvider"
    static let explosionThreshold = 50.0
    private static let fallbackPollInterval: TimeInterval = 10.0
    private static let maxTransientRetries = 3

    @Published private(set) var providers: [ProviderUsage] = []
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var now: Date = Date()
    @Published var expandedProvider: ProviderID? = .antigravity

    /// The lab pinned into the macOS menu bar (pixel logo + live percentage)
    @Published var selectedProvider: ProviderID = .antigravity {
        didSet {
            UserDefaults.standard.set(selectedProvider.rawValue, forKey: Self.selectedProviderKey)
        }
    }

    /// Map of provider -> timestamp of most recent 50% explosion trigger
    @Published var explosionTriggers: [ProviderID: Date] = [:]

    /// Optional simulation override for testing the 50% explosion animation
    @Published var simulatedProvider: ProviderID? = nil
    @Published var simulatedPercent: Double? = nil

    /// Callback invoked whenever a provider crosses 50% (or user triggers test explosion)
    var onThresholdExplosion: ((ProviderID, Int) -> Void)?

    /// Providers whose last known reading was below 50% used (> 50% left), i.e. not yet
    /// exploded for this quota cycle. A provider explodes once when it reaches >= 50% used
    /// (<= 50% left) and is re-armed only after a real reading drops back under 50% used.
    private var armedProviders: Set<ProviderID> = []
    private var simulationToken = 0
    private var timer: Timer?
    private var watcher: CacheDirectoryWatcher?
    private var retryWorkItem: DispatchWorkItem?
    private var transientFailureCounts: [ProviderID: Int] = [:]

    private let cacheDir: URL
    /// Runs `agy usage --json` when T3 Code has no Antigravity quota (see AgyUsageFallback)
    private let agyFallback = AgyUsageFallback()

    init(cacheDir: URL? = nil) {
        self.cacheDir = cacheDir ?? FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".t3/caches", isDirectory: true)
        if let raw = UserDefaults.standard.string(forKey: Self.selectedProviderKey),
           let saved = ProviderID(rawValue: raw) {
            selectedProvider = saved
            expandedProvider = saved
        }
        reload()
        startWatching()
    }

    deinit {
        timer?.invalidate()
        retryWorkItem?.cancel()
        watcher?.stop()
    }

    /// Most recent `checkedAt` reported by T3 Code (or the Antigravity CLI fallback)
    var latestCheckedAt: Date? {
        effectiveProviders.compactMap(\.checkedAt).max()
    }

    /// Usage for the lab currently pinned into the menu bar
    var selectedUsage: ProviderUsage? {
        effectiveProviders.first { $0.provider == selectedProvider }
    }

    var effectiveProviders: [ProviderUsage] {
        providers.map { item in
            if item.provider == simulatedProvider, let sim = simulatedPercent {
                let updatedWindows = item.windows.enumerated().map { idx, w in
                    if idx == 0 {
                        return UsageWindow(
                            id: w.id,
                            kind: w.kind,
                            label: w.label,
                            usedPercent: sim,
                            resetsAt: w.resetsAt,
                            windowDurationMins: w.windowDurationMins
                        )
                    }
                    return w
                }
                let fallback = updatedWindows.isEmpty
                    ? [UsageWindow(id: "sim", kind: "session", label: "5-hour", usedPercent: sim, resetsAt: Date().addingTimeInterval(7200), windowDurationMins: 300)]
                    : updatedWindows
                return ProviderUsage(
                    provider: item.provider,
                    windows: fallback,
                    checkedAt: Date(),
                    isAvailable: true,
                    bankedResets: item.bankedResets,
                    bankedResetsNextExpiry: item.bankedResetsNextExpiry
                )
            }
            return item
        }
    }

    /// Card click: selecting a lab pins it to the menu bar and expands its quota windows;
    /// clicking the already-selected lab toggles its expanded windows.
    func select(_ provider: ProviderID) {
        if selectedProvider == provider {
            expandedProvider = (expandedProvider == provider) ? nil : provider
        } else {
            selectedProvider = provider
            expandedProvider = provider
        }
    }

    func reload(forceFallbackRefresh: Bool = false) {
        // Re-attach FSEvents if ~/.t3/caches was created or recreated since last check
        if let watcher, !watcher.isWatchingTarget {
            watcher.ensureStarted()
        }
        let currentNow = Date()
        let previousByProvider = Dictionary(uniqueKeysWithValues: providers.map { ($0.provider, $0) })
        var loaded: [ProviderUsage] = []
        var needsTransientRetry = false

        for provider in ProviderID.allCases {
            let fileURL = cacheDir.appendingPathComponent(provider.cacheFilename)
            let fileExists = FileManager.default.fileExists(atPath: fileURL.path)

            if let data = try? Data(contentsOf: fileURL),
               let doc = try? JSONDecoder().decode(T3CacheDocument.self, from: data) {
                transientFailureCounts[provider] = 0

                if let limits = doc.usageLimits {
                    var checkedAt = DateParsers.parse(limits.checkedAt)
                    var rawWindows: [UsageWindow] = (limits.windows ?? []).map { w in
                        UsageWindow(
                            id: w.id,
                            kind: w.kind ?? "session",
                            label: w.label ?? w.id,
                            usedPercent: w.usedPercent ?? 0,
                            resetsAt: DateParsers.parse(w.resetsAt),
                            windowDurationMins: w.windowDurationMins
                        )
                    }
                    rawWindows = UsageWindow.sortT3Order(rawWindows)
                    var windows = UsageWindow.applyWeeklyExhaustion(
                        rawWindows,
                        provider: provider,
                        checkedAt: checkedAt,
                        now: currentNow
                    )
                    var unavailableMessage = limits.resolvedUnavailableMessage(hasWindows: !windows.isEmpty)

                    if provider == .antigravity && windows.isEmpty {
                        agyFallback.refreshIfStale(force: forceFallbackRefresh) { [weak self] in
                            Task { @MainActor [weak self] in self?.reload() }
                        }
                        let fallback = agyFallback.windows
                        if !fallback.isEmpty {
                            windows = fallback
                            checkedAt = agyFallback.checkedAt
                            unavailableMessage = nil
                        }
                    }

                    loaded.append(ProviderUsage(
                        provider: provider,
                        windows: windows,
                        checkedAt: checkedAt,
                        isAvailable: !windows.isEmpty,
                        bankedResets: limits.resetCredits?.availableCount,
                        bankedResetsNextExpiry: DateParsers.parse(limits.resetCredits?.nextExpiresAt),
                        unavailableMessage: unavailableMessage
                    ))
                } else {
                    loaded.append(fallbackOrUnavailable(
                        for: provider,
                        forceFallbackRefresh: forceFallbackRefresh
                    ))
                }
            } else if fileExists,
                      let previous = previousByProvider[provider],
                      (transientFailureCounts[provider] ?? 0) < Self.maxTransientRetries {
                // Likely mid-write (non-atomic truncate/write); keep previous reading and retry quickly
                transientFailureCounts[provider] = (transientFailureCounts[provider] ?? 0) + 1
                needsTransientRetry = true
                loaded.append(previous)
            } else {
                transientFailureCounts[provider] = 0
                loaded.append(fallbackOrUnavailable(
                    for: provider,
                    forceFallbackRefresh: forceFallbackRefresh
                ))
            }
        }

        if loaded != self.providers {
            self.providers = loaded
        }
        self.now = currentNow
        self.lastUpdated = currentNow

        if needsTransientRetry {
            scheduleTransientRetry()
        } else {
            retryWorkItem?.cancel()
            retryWorkItem = nil
        }

        evaluateThresholds()
    }

    private func fallbackOrUnavailable(
        for provider: ProviderID,
        forceFallbackRefresh: Bool
    ) -> ProviderUsage {
        if provider == .antigravity {
            agyFallback.refreshIfStale(force: forceFallbackRefresh) { [weak self] in
                Task { @MainActor [weak self] in self?.reload() }
            }
            let fallback = agyFallback.windows
            if !fallback.isEmpty {
                return ProviderUsage(
                    provider: provider,
                    windows: fallback,
                    checkedAt: agyFallback.checkedAt,
                    isAvailable: true
                )
            }
        }
        return ProviderUsage(provider: provider, windows: [], checkedAt: nil, isAvailable: false)
    }

    private func scheduleTransientRetry() {
        retryWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor [weak self] in
                self?.reload()
            }
        }
        retryWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    /// Fires the explosion for every provider that went from < 50% used (> 50% left) to >= 50%
    /// used (<= 50% left) since its last known reading. Unavailable readings are ignored so a
    /// transient read failure can neither re-arm nor trigger a provider.
    private func evaluateThresholds() {
        for item in effectiveProviders where item.isAvailable {
            if item.headlineUsedPercent >= Self.explosionThreshold {
                if armedProviders.remove(item.provider) != nil {
                    fireExplosion(for: item.provider, percent: item.remainingPercent)
                }
            } else {
                armedProviders.insert(item.provider)
            }
        }
    }

    func fireExplosion(for provider: ProviderID, percent: Int) {
        let triggeredAt = Date()
        explosionTriggers[provider] = triggeredAt
        onThresholdExplosion?(provider, percent)

        // Clear trigger after the explosion completes so TimelineView stops ticking at 60Hz
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            guard let self, self.explosionTriggers[provider] == triggeredAt else { return }
            self.explosionTriggers[provider] = nil
        }
    }

    /// Demo/test button so user can preview the 50% explosion animation immediately
    func triggerTestExplosion() {
        let target = selectedProvider

        // Already at/over 50% used (<= 50% left) for real: replay the blast with the live reading
        if let live = providers.first(where: { $0.provider == target }),
           live.isAvailable, live.headlineUsedPercent >= Self.explosionThreshold {
            fireExplosion(for: target, percent: live.remainingPercent)
            return
        }

        simulatedProvider = target
        simulatedPercent = 50.0
        armedProviders.remove(target)
        fireExplosion(for: target, percent: 50)
        evaluateThresholds()

        // Restore live reading after 3.2 seconds
        simulationToken += 1
        let token = simulationToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) { [weak self] in
            guard let self, self.simulationToken == token else { return }
            self.simulatedProvider = nil
            self.simulatedPercent = nil
            // Re-arms the provider if its live usage is still under 50%
            self.evaluateThresholds()
        }
    }

    private func startWatching() {
        // Fallback periodic refresh every 10s (also keeps reset countdowns fresh)
        let pollTimer = Timer(timeInterval: Self.fallbackPollInterval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.reload()
            }
        }
        pollTimer.tolerance = 1.0
        RunLoop.main.add(pollTimer, forMode: .common)
        self.timer = pollTimer

        // FSEvents stream on ~/.t3/caches for sub-second updates on both atomic renames and in-place writes
        let filenames = Set(ProviderID.allCases.map(\.cacheFilename))
        let fsWatcher = CacheDirectoryWatcher(directory: cacheDir, filenames: filenames) { [weak self] in
            Task { @MainActor [weak self] in
                self?.reload()
            }
        }
        fsWatcher.ensureStarted()
        self.watcher = fsWatcher
    }
}
