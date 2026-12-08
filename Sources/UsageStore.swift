import Foundation
import Combine
import CoreServices

/// Watches `~/.t3/caches` via macOS FSEvents so both atomic renames (T3 Code's
/// `writeFileStringAtomically`) and in-place writes trigger reloads well within 1 second,
/// even if the directory is created, deleted or recreated after launch.
/// Every lifecycle change and every event callback runs on one serial queue.
private final class CacheDirectoryWatcher: @unchecked Sendable {
    private let targetDir: URL
    private let watchedFilenames: Set<String>
    private let onChange: @Sendable () -> Void
    private let queue = DispatchQueue(label: "dev.maljch.usagebar.fsevents", qos: .utility)
    // Only touched on `queue`
    private var stream: FSEventStreamRef?
    private var watchedPath: String?
    private var targetPath = ""

    init(directory: URL, filenames: Set<String>, onChange: @escaping @Sendable () -> Void) {
        self.targetDir = directory
        self.watchedFilenames = filenames
        self.onChange = onChange
    }

    deinit {
        stopStream()
    }

    /// Watches `~/.t3/caches` if it exists, else `~/.t3` so we attach as soon as `caches`
    /// is created. If neither exists, the periodic poll calls this again later. Cheap when
    /// nothing changed, so it doubles as the recovery path.
    func ensureStarted() {
        queue.async { [self] in reconfigure() }
    }

    private static func normalize(_ path: String) -> String {
        var p = path
        while p.count > 1 && p.hasSuffix("/") { p.removeLast() }
        return p
    }

    /// The real path FSEvents reports (for example /private/var for /var), or nil if missing
    private static func realPath(_ url: URL) -> String? {
        guard let resolved = realpath(url.path, nil) else { return nil }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    private func reconfigure() {
        let parentURL = targetDir.deletingLastPathComponent()
        let parentPath = Self.realPath(parentURL) ?? Self.normalize(parentURL.path)
        let existingTarget = Self.realPath(targetDir)
        targetPath = existingTarget ?? (parentPath as NSString).appendingPathComponent(targetDir.lastPathComponent)
        let desired: String?
        if existingTarget != nil {
            desired = targetPath
        } else if FileManager.default.fileExists(atPath: parentPath) {
            desired = parentPath
        } else {
            desired = nil
        }
        if stream != nil && watchedPath == desired { return }
        stopStream()
        guard let desired else { return }

        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )
        let flags = FSEventStreamCreateFlags(
            kFSEventStreamCreateFlagFileEvents
                | kFSEventStreamCreateFlagNoDefer
                | kFSEventStreamCreateFlagUseCFTypes
                | kFSEventStreamCreateFlagIgnoreSelf
                | kFSEventStreamCreateFlagWatchRoot
        )
        let callback: FSEventStreamCallback = { _, info, numEvents, eventPaths, eventFlags, _ in
            guard let info else { return }
            let watcher = Unmanaged<CacheDirectoryWatcher>.fromOpaque(info).takeUnretainedValue()
            watcher.handleEvents(count: numEvents, eventPaths: eventPaths, eventFlags: eventFlags)
        }
        guard let created = FSEventStreamCreate(
            kCFAllocatorDefault,
            callback,
            &context,
            [desired] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.15,
            flags
        ) else { return }

        FSEventStreamSetDispatchQueue(created, queue)
        guard FSEventStreamStart(created) else {
            FSEventStreamInvalidate(created)
            FSEventStreamRelease(created)
            return
        }
        stream = created
        watchedPath = desired
    }

    private func stopStream() {
        guard let current = stream else { return }
        stream = nil
        watchedPath = nil
        FSEventStreamStop(current)
        FSEventStreamInvalidate(current)
        FSEventStreamRelease(current)
    }

    /// Runs on `queue`. Scans the whole batch so a relevant event and a RootChanged in the
    /// same batch are both honored.
    private func handleEvents(
        count: Int,
        eventPaths: UnsafeMutableRawPointer,
        eventFlags: UnsafePointer<FSEventStreamEventFlags>
    ) {
        let paths = unsafeBitCast(eventPaths, to: CFArray.self) as? [String] ?? []
        let rescanFlags = FSEventStreamEventFlags(
            kFSEventStreamEventFlagRootChanged | kFSEventStreamEventFlagMustScanSubDirs
        )
        var relevant = paths.isEmpty
        var reconfigureNeeded = false

        for i in 0..<count {
            if eventFlags[i] & rescanFlags != 0 {
                relevant = true
                reconfigureNeeded = true
                continue
            }
            guard i < paths.count else { continue }
            let path = Self.normalize(paths[i])
            if path == targetPath {
                // `caches` itself was created, removed or renamed
                relevant = true
                reconfigureNeeded = true
            } else if (path as NSString).deletingLastPathComponent == targetPath,
                      watchedFilenames.contains((path as NSString).lastPathComponent) {
                relevant = true
            }
        }

        // Reconfigure after this callback returns, never from inside it
        if reconfigureNeeded { queue.async { [self] in reconfigure() } }
        if relevant { onChange() }
    }
}

/// Reads and decodes the T3 Code cache files off the main thread. Decoded limits are cached
/// by file identity (inode, modification time, size) so polling skips unchanged files.
private final class CacheLoader: @unchecked Sendable {
    enum FileState: Sendable {
        case missing
        /// Exists but could not be read or decoded (for example mid-write)
        case unreadable
        case loaded(T3UsageLimits?)
    }

    private struct Identity: Equatable {
        let inode: UInt64
        let modified: Date?
        let size: UInt64
    }

    private let dir: URL
    private let queue = DispatchQueue(label: "dev.maljch.usagebar.loader", qos: .userInitiated)
    // Only touched on `queue`
    private var cache: [ProviderID: (Identity, T3UsageLimits?)] = [:]

    init(dir: URL) {
        self.dir = dir
    }

    func load(bypassCache: Bool, completion: @escaping @MainActor @Sendable ([ProviderID: FileState]) -> Void) {
        queue.async { [self] in
            var states: [ProviderID: FileState] = [:]
            for provider in ProviderID.allCases {
                states[provider] = read(provider, bypassCache: bypassCache)
            }
            Task { @MainActor in completion(states) }
        }
    }

    private func read(_ provider: ProviderID, bypassCache: Bool) -> FileState {
        let path = dir.appendingPathComponent(provider.cacheFilename).path
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: path) else {
            cache[provider] = nil
            return .missing
        }
        let identity = Identity(
            inode: (attrs[.systemFileNumber] as? NSNumber)?.uint64Value ?? 0,
            modified: attrs[.modificationDate] as? Date,
            size: (attrs[.size] as? NSNumber)?.uint64Value ?? 0
        )
        if !bypassCache, let (cached, limits) = cache[provider], cached == identity {
            return .loaded(limits)
        }
        guard let data = FileManager.default.contents(atPath: path),
              let doc = try? JSONDecoder().decode(T3CacheDocument.self, from: data) else {
            cache[provider] = nil
            return .unreadable
        }
        cache[provider] = (identity, doc.usageLimits)
        return .loaded(doc.usageLimits)
    }
}

@MainActor
final class UsageStore: ObservableObject {
    private static let selectedProviderKey = "selectedProvider"
    private static let pollInterval: TimeInterval = 10.0
    private static let maxTransientRetries = 3

    /// "Test 50%": shows `provider` at 50% used until the live reading is restored
    struct Simulation: Equatable {
        let provider: ProviderID
        let startedAt: Date
    }

    @Published private(set) var providers: [ProviderUsage] = []
    /// When Usage Bar last finished reading the caches
    @Published private(set) var lastUpdated: Date?
    /// Clock for reset countdowns
    @Published private(set) var now = Date()
    @Published var expandedProvider: ProviderID? = .antigravity

    /// The lab pinned into the macOS menu bar (pixel logo + live percentage)
    @Published var selectedProvider: ProviderID = .antigravity {
        didSet {
            UserDefaults.standard.set(selectedProvider.rawValue, forKey: Self.selectedProviderKey)
        }
    }

    /// Map of provider -> timestamp of most recent 50% explosion trigger
    @Published var explosionTriggers: [ProviderID: Date] = [:]
    @Published private(set) var simulation: Simulation?

    /// Called whenever a provider reaches 50% left (or the user triggers a test explosion)
    var onThresholdExplosion: ((ProviderID) -> Void)?

    /// Providers whose last known reading showed more than 50% left, i.e. not yet exploded
    /// for this quota cycle. A provider explodes once when it shows 50% left or less and is
    /// re-armed only after a real reading shows more than 50% left again.
    private var armedProviders: Set<ProviderID> = []
    private var simulationToken = 0
    private var timer: Timer?
    private var watcher: CacheDirectoryWatcher?
    private var retryWorkItem: DispatchWorkItem?
    private var transientFailureCounts: [ProviderID: Int] = [:]

    private let loader: CacheLoader
    private var loadInFlight = false
    private var pendingLoad: (bypassCache: Bool, forceFallback: Bool)?
    /// Runs `agy usage --json` when T3 Code has no Antigravity quota (see AgyUsageFallback)
    private let agyFallback = AgyUsageFallback()

    init(cacheDir: URL? = nil) {
        let dir = cacheDir ?? FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".t3/caches", isDirectory: true)
        loader = CacheLoader(dir: dir)
        if let raw = UserDefaults.standard.string(forKey: Self.selectedProviderKey),
           let saved = ProviderID(rawValue: raw) {
            selectedProvider = saved
            expandedProvider = saved
        }
        refresh()
        startWatching(dir)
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
        guard let sim = simulation else { return providers }
        return providers.map { item in
            guard item.provider == sim.provider else { return item }
            var windows = item.windows
            if let first = windows.first {
                windows[0] = UsageWindow(id: first.id, kind: first.kind, label: first.label,
                                         usedPercent: 50, resetsAt: first.resetsAt)
            } else {
                windows = [UsageWindow(id: "sim", kind: "session", label: "5-hour", usedPercent: 50,
                                       resetsAt: sim.startedAt.addingTimeInterval(7200))]
            }
            return ProviderUsage(
                provider: item.provider,
                windows: windows,
                checkedAt: sim.startedAt,
                isAvailable: true,
                bankedResets: item.bankedResets,
                bankedResetsNextExpiry: item.bankedResetsNextExpiry
            )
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

    /// Popover opening: refresh countdowns now and ask for one background reload.
    func popoverWillOpen() {
        now = Date()
        refresh()
    }

    /// Requests a background reload. Requests made while one is running are merged into a
    /// single follow-up. `bypassCache` re-reads every file; `forceFallback` also re-runs agy.
    func refresh(bypassCache: Bool = false, forceFallback: Bool = false) {
        if loadInFlight {
            let pending = pendingLoad
            pendingLoad = (bypassCache || pending?.bypassCache == true,
                           forceFallback || pending?.forceFallback == true)
            return
        }
        loadInFlight = true
        loader.load(bypassCache: bypassCache) { [weak self] states in
            guard let self else { return }
            loadInFlight = false
            apply(states, forceFallback: forceFallback)
            if let next = pendingLoad {
                pendingLoad = nil
                refresh(bypassCache: next.bypassCache, forceFallback: next.forceFallback)
            }
        }
    }

    private func apply(_ states: [ProviderID: CacheLoader.FileState], forceFallback: Bool) {
        let currentNow = Date()
        let previous = Dictionary(uniqueKeysWithValues: providers.map { ($0.provider, $0) })
        var loaded: [ProviderUsage] = []
        var needsTransientRetry = false

        for provider in ProviderID.allCases {
            let failures = transientFailureCounts[provider] ?? 0
            switch states[provider] ?? .missing {
            case .loaded(let limits):
                transientFailureCounts[provider] = 0
                loaded.append(usage(for: provider, limits: limits, now: currentNow, forceFallback: forceFallback))
            case .unreadable where previous[provider] != nil && failures < Self.maxTransientRetries:
                // Likely mid-write (non-atomic truncate/write); keep previous reading and retry quickly
                transientFailureCounts[provider] = failures + 1
                needsTransientRetry = true
                loaded.append(previous[provider]!)
            case .unreadable, .missing:
                transientFailureCounts[provider] = 0
                loaded.append(usage(for: provider, limits: nil, now: currentNow, forceFallback: forceFallback))
            }
        }

        if loaded != providers {
            providers = loaded
        }
        now = currentNow
        lastUpdated = currentNow

        retryWorkItem?.cancel()
        retryWorkItem = nil
        if needsTransientRetry {
            let work = DispatchWorkItem { [weak self] in
                MainActor.assumeIsolated { self?.refresh(bypassCache: true) }
            }
            retryWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
        }

        evaluateThresholds()
    }

    private func usage(for provider: ProviderID, limits: T3UsageLimits?, now: Date, forceFallback: Bool) -> ProviderUsage {
        var checkedAt = DateParsers.parse(limits?.checkedAt)
        var windows = UsageWindow.applyWeeklyExhaustion(
            UsageWindow.sortT3Order(limits?.windows?.compactMap(\.window) ?? []),
            provider: provider,
            checkedAt: checkedAt,
            now: now
        )
        var unavailableMessage = limits?.resolvedUnavailableMessage(hasWindows: !windows.isEmpty)

        if provider == .antigravity && windows.isEmpty {
            agyFallback.refreshIfStale(force: forceFallback) { [weak self] in
                self?.refresh()
            }
            let fallback = agyFallback.snapshot
            if !fallback.windows.isEmpty {
                windows = fallback.windows
                checkedAt = fallback.checkedAt
                unavailableMessage = nil
            }
        }

        return ProviderUsage(
            provider: provider,
            windows: windows,
            checkedAt: checkedAt,
            isAvailable: !windows.isEmpty,
            bankedResets: limits?.resetCredits?.availableCount,
            bankedResetsNextExpiry: DateParsers.parse(limits?.resetCredits?.nextExpiresAt),
            unavailableMessage: unavailableMessage
        )
    }

    /// Fires the explosion for every provider that went from more than 50% left to 50% left
    /// or less since its last known reading. Unavailable readings are ignored so a transient
    /// read failure can neither re-arm nor trigger a provider.
    private func evaluateThresholds() {
        for item in effectiveProviders where item.isAvailable {
            if item.isHalfwayOrMore {
                if armedProviders.remove(item.provider) != nil {
                    fireExplosion(for: item.provider)
                }
            } else {
                armedProviders.insert(item.provider)
            }
        }
    }

    private func fireExplosion(for provider: ProviderID) {
        let triggeredAt = Date()
        explosionTriggers[provider] = triggeredAt
        onThresholdExplosion?(provider)

        // Clear trigger after the explosion completes so TimelineView stops ticking at 60Hz
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            guard let self, self.explosionTriggers[provider] == triggeredAt else { return }
            self.explosionTriggers[provider] = nil
        }
    }

    /// Demo/test button so user can preview the 50% explosion animation immediately
    func triggerTestExplosion() {
        let target = selectedProvider

        // Already at 50% left or less for real: replay the blast with the live reading
        if let live = providers.first(where: { $0.provider == target }),
           live.isAvailable, live.isHalfwayOrMore {
            fireExplosion(for: target)
            return
        }

        simulation = Simulation(provider: target, startedAt: Date())
        armedProviders.remove(target)
        fireExplosion(for: target)
        evaluateThresholds()

        // Restore live reading after 3.2 seconds
        simulationToken += 1
        let token = simulationToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) { [weak self] in
            guard let self, self.simulationToken == token else { return }
            self.simulation = nil
            // Re-arms the provider if its live reading is still above 50% left
            self.evaluateThresholds()
        }
    }

    private func startWatching(_ dir: URL) {
        // FSEvents stream on ~/.t3/caches for sub-second updates on both atomic renames and in-place writes
        let filenames = Set(ProviderID.allCases.map(\.cacheFilename))
        let fsWatcher = CacheDirectoryWatcher(directory: dir, filenames: filenames) { [weak self] in
            Task { @MainActor [weak self] in
                self?.refresh(bypassCache: true)
            }
        }
        fsWatcher.ensureStarted()
        watcher = fsWatcher

        // Fallback poll every 10s: catches anything FSEvents missed, keeps the menu bar
        // percentage and reset countdowns fresh, and re-attaches the watcher if needed
        let pollTimer = Timer(timeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.watcher?.ensureStarted()
                self?.refresh()
            }
        }
        pollTimer.tolerance = 1.0
        RunLoop.main.add(pollTimer, forMode: .common)
        timer = pollTimer
    }
}
