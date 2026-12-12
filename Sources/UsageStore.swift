import Foundation
import Combine
import CoreServices

/// Watches `~/.t3/caches` via macOS FSEvents so both atomic renames (T3 Code's
/// `writeFileStringAtomically`) and in-place writes trigger reloads well within 1 second,
/// even if the directory is created, deleted or recreated after launch.
/// Every lifecycle change and every event callback runs on one serial queue.
private final class CacheDirectoryWatcher: @unchecked Sendable {
    private let targetDir: URL
    private let watchedFilenames: Set<String>?
    private let onChange: @Sendable () -> Void
    private let queue = DispatchQueue(label: "dev.maljch.usagebar.fsevents", qos: .utility)
    // Only touched on `queue`
    private var stream: FSEventStreamRef?
    private var watchedPath: String?
    private var targetPath = ""

    init(directory: URL, filenames: Set<String>? = nil, onChange: @escaping @Sendable () -> Void) {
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
                      watchedFilenames?.contains((path as NSString).lastPathComponent) ?? path.hasSuffix(".json") {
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
    private var instances: [String: UsageAccount.Instance] = [:]
    private var cache: [String: (Identity, T3CacheDocument)] = [:]

    init(dir: URL) {
        self.dir = dir
    }

    func load(bypassCache: Bool, completion: @escaping @MainActor @Sendable ([(UsageAccount, FileState)]) -> Void) {
        queue.async { [self] in
            let settings = dir.deletingLastPathComponent().appendingPathComponent("userdata/settings.json")
            do {
                let data = FileManager.default.fileExists(atPath: settings.path) ? try Data(contentsOf: settings) : nil
                instances = try UsageAccount.decodeInstances(settings: data)
            } catch {
                // Keep the last complete configuration during a partial settings write.
            }

            let core = UsageAccount.coreAccounts(instances: instances)
            let coreIDs = Set(core.map(\.id))
            let disabledCoreDrivers = Set(
                ProviderID.coreProviders.map(\.driver).filter { instances[$0]?.enabled == false }
            )

            // Discover any other enabled T3 provider in ~/.t3/caches/*.json that offers usageLimits
            let cacheFiles = (try? FileManager.default.contentsOfDirectory(
                at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
            )) ?? []

            var dynamic: [(UsageAccount, FileState)] = []
            var seenIDs = coreIDs

            for fileURL in cacheFiles where fileURL.pathExtension == "json" {
                let id = fileURL.deletingPathExtension().lastPathComponent
                guard !id.isEmpty, !id.contains("/"), !id.hasPrefix("."),
                      !coreIDs.contains(id), !disabledCoreDrivers.contains(id) else { continue }
                let instance = instances[id]
                if instance?.enabled == false { continue }

                seenIDs.insert(id)
                guard case .loaded(let doc) = readDocument(id, bypassCache: bypassCache) else { continue }
                if instance?.enabled != true && doc.enabled == false { continue }
                guard let limits = doc.usageLimits, limits.offersUsage else { continue }

                let driver = instance?.driver ?? doc.driver ?? id
                let provider = ProviderID(driver: driver)
                let label = instance?.displayName?.trimmingCharacters(in: .whitespacesAndNewlines)
                let docLabel = doc.displayName?.trimmingCharacters(in: .whitespacesAndNewlines)
                let name = (label?.isEmpty == false ? label! : nil)
                    ?? (docLabel?.isEmpty == false ? docLabel! : nil)
                    ?? provider.displayName
                let account = UsageAccount(id: id, provider: provider, displayName: name)
                dynamic.append((account, .loaded(limits)))
            }

            dynamic.sort { lhs, rhs in
                let cmp = lhs.0.displayName.localizedCaseInsensitiveCompare(rhs.0.displayName)
                if cmp != .orderedSame { return cmp == .orderedAscending }
                return lhs.0.id < rhs.0.id
            }

            cache = cache.filter { seenIDs.contains($0.key) }

            let coreStates: [(UsageAccount, FileState)] = core.map { account in
                switch readDocument(account.id, bypassCache: bypassCache) {
                case .missing: return (account, .missing)
                case .unreadable: return (account, .unreadable)
                case .loaded(let doc): return (account, .loaded(doc.usageLimits))
                }
            }

            let combined = coreStates + dynamic
            let disambiguated = UsageAccount.disambiguate(combined.map(\.0))
            let states = Array(zip(disambiguated, combined.map(\.1)))
            Task { @MainActor in completion(states) }
        }
    }

    private enum DocState {
        case missing
        case unreadable
        case loaded(T3CacheDocument)
    }

    private func readDocument(_ provider: String, bypassCache: Bool) -> DocState {
        let path = dir.appendingPathComponent(provider + ".json").path
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: path) else {
            cache[provider] = nil
            return .missing
        }
        let identity = Identity(
            inode: (attrs[.systemFileNumber] as? NSNumber)?.uint64Value ?? 0,
            modified: attrs[.modificationDate] as? Date,
            size: (attrs[.size] as? NSNumber)?.uint64Value ?? 0
        )
        if !bypassCache, let (cached, doc) = cache[provider], cached == identity {
            return .loaded(doc)
        }
        guard let data = FileManager.default.contents(atPath: path) else {
            cache[provider] = nil
            return .unreadable
        }
        guard let doc = try? JSONDecoder().decode(T3CacheDocument.self, from: data) else {
            cache[provider] = nil
            return .unreadable
        }
        cache[provider] = (identity, doc)
        return .loaded(doc)
    }
}

@MainActor
final class UsageStore: ObservableObject {
    private static let selectedProviderKey = "selectedAccountID"
    private static let pollInterval: TimeInterval = 10.0
    private static let maxTransientRetries = 3

    /// "Test 50%": shows `provider` at 50% used until the live reading is restored
    struct Simulation: Equatable {
        let provider: String
        let startedAt: Date
    }

    @Published private(set) var providers: [ProviderUsage] = []
    /// When Usage Bar last finished reading the caches
    @Published private(set) var lastUpdated: Date?
    /// Clock for reset countdowns
    @Published private(set) var now = Date()
    @Published var expandedProvider: String? = "antigravity"

    /// The lab pinned into the macOS menu bar (pixel logo + live percentage)
    @Published var selectedProvider: String = "antigravity" {
        didSet {
            UserDefaults.standard.set(selectedProvider, forKey: Self.selectedProviderKey)
        }
    }

    /// Map of provider -> timestamp of most recent 50% explosion trigger
    @Published var explosionTriggers: [String: Date] = [:]
    @Published private(set) var refills: [String: QuotaRefill] = [:]
    private var pendingRefills: [String: ProviderUsage] = [:]
    private var popoverVisible = false
    var onPinnedRefill: ((Double, Double) -> Void)?
    @Published private(set) var simulation: Simulation?

    /// Called whenever a provider reaches 50% left (or the user triggers a test explosion)
    var onThresholdExplosion: ((ProviderID) -> Void)?

    /// Providers whose last known reading showed more than 50% left, i.e. not yet exploded
    /// for this quota cycle. A provider explodes once when it shows 50% left or less and is
    /// re-armed only after a real reading shows more than 50% left again.
    private var armedProviders: Set<String> = []
    private var simulationToken = 0
    private var timer: Timer?
    private var watchers: [CacheDirectoryWatcher] = []
    private var retryWorkItem: DispatchWorkItem?
    private var transientFailureCounts: [String: Int] = [:]

    enum RefreshStatus { case idle, refreshing, updated, partial, cached, unchanged }
    @Published private(set) var refreshStatus: RefreshStatus = .idle
    private let requestLimits: @Sendable () async -> Bool
    private var manualResult: (success: Bool, previous: [String: Date], deadline: ContinuousClock.Instant)?
    private var retryManualRead: Task<Void, Never>?
    private var clearStatus: Task<Void, Never>?

    private let loader: CacheLoader
    private var loadInFlight = false
    private var pendingLoad: (bypassCache: Bool, forceFallback: Bool)?
    /// Runs `agy usage --json` when T3 Code has no Antigravity quota (see AgyUsageFallback)
    private let agyFallback = AgyUsageFallback()

    init(cacheDir: URL? = nil, requestLimits: @escaping @Sendable () async -> Bool = { await T3Refresh.request() }) {
        self.requestLimits = requestLimits
        let dir = cacheDir ?? FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".t3/caches", isDirectory: true)
        loader = CacheLoader(dir: dir)
        let legacy = UserDefaults.standard.string(forKey: "selectedProvider").flatMap(ProviderID.init(legacyRawValue:))
        if let saved = UserDefaults.standard.string(forKey: Self.selectedProviderKey) ?? legacy?.driver {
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
        effectiveProviders.first { $0.id == selectedProvider }
    }

    var effectiveProviders: [ProviderUsage] {
        guard let sim = simulation else { return providers }
        return providers.map { item in
            guard item.id == sim.provider else { return item }
            var windows = item.windows
            if let first = windows.first {
                windows[0] = UsageWindow(id: first.id, kind: first.kind, label: first.label,
                                         usedPercent: 50, resetsAt: first.resetsAt)
            } else {
                windows = [UsageWindow(id: "sim", kind: "session", label: "5-hour", usedPercent: 50,
                                       resetsAt: sim.startedAt.addingTimeInterval(7200))]
            }
            return ProviderUsage(
                account: item.account,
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
    func select(_ provider: String) {
        if selectedProvider == provider {
            expandedProvider = (expandedProvider == provider) ? nil : provider
        } else {
            selectedProvider = provider
            expandedProvider = provider
        }
    }

    func popoverDidClose() { popoverVisible = false }

    private func showRefill(_ previous: ProviderUsage) {
        let id = previous.id
        let refill = QuotaRefill(previous: previous, started: Date())
        refills[id] = refill
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            guard self?.refills[id]?.started == refill.started else { return }
            self?.refills[id] = nil
        }
    }

    func popoverWillOpen() {
        popoverVisible = true
        for old in pendingRefills.values { showRefill(old) }
        pendingRefills.removeAll()
        now = Date()
        refresh()
    }

    func refreshNow() {
        guard refreshStatus != .refreshing else { return }
        clearStatus?.cancel()
        refreshStatus = .refreshing
        let previous = Dictionary(uniqueKeysWithValues: providers.map { ($0.id, $0.checkedAt ?? .distantPast) })
        Task {
            let success = await requestLimits()
            manualResult = (success, previous, .now + .seconds(4))
            refresh(bypassCache: true, forceFallback: true)
        }
    }

    private func finishManualRefresh() {
        guard let result = manualResult else { return }
        retryManualRead?.cancel()
        // T3 can acknowledge the RPC before the last provider has published its cache.
        let updated = providers.filter {
            ($0.checkedAt ?? .distantPast) > (result.previous[$0.id] ?? .distantPast)
        }
        let pending = providers.contains {
            $0.isAvailable && ($0.checkedAt ?? .distantPast) <= (result.previous[$0.id] ?? .distantPast)
        }
        if result.success && pending && ContinuousClock.now < result.deadline {
            retryManualRead = Task {
                try? await Task.sleep(for: .milliseconds(300))
                if !Task.isCancelled { refresh() }
            }
            return
        }
        manualResult = nil
        if !result.success { refreshStatus = .cached }
        else if updated.isEmpty { refreshStatus = .unchanged }
        else { refreshStatus = pending ? .partial : .updated }
        clearStatus = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled { self?.refreshStatus = .idle }
        }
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
            if manualResult != nil && pendingLoad?.forceFallback != true { finishManualRefresh() }
            if let next = pendingLoad {
                pendingLoad = nil
                refresh(bypassCache: next.bypassCache, forceFallback: next.forceFallback)
            }
        }
    }

    private func apply(_ states: [(UsageAccount, CacheLoader.FileState)], forceFallback: Bool) {
        let currentNow = Date()
        let previous = Dictionary(uniqueKeysWithValues: providers.map { ($0.id, $0) })
        var loaded: [ProviderUsage] = []
        var needsTransientRetry = false

        for (account, state) in states {
            let provider = account.id
            let failures = transientFailureCounts[provider] ?? 0
            switch state {
            case .loaded(let limits):
                transientFailureCounts[provider] = 0
                loaded.append(usage(for: account, limits: limits, now: currentNow, forceFallback: forceFallback))
            case .unreadable where previous[provider] != nil && failures < Self.maxTransientRetries:
                // Likely mid-write (non-atomic truncate/write); keep previous reading and retry quickly
                transientFailureCounts[provider] = failures + 1
                needsTransientRetry = true
                loaded.append(previous[provider]!)
            case .unreadable, .missing:
                transientFailureCounts[provider] = 0
                loaded.append(usage(for: account, limits: nil, now: currentNow, forceFallback: forceFallback))
            }
        }

        if loaded != providers {
            let active = Set(loaded.map(\.id))
            armedProviders.formIntersection(active)
            transientFailureCounts = transientFailureCounts.filter { active.contains($0.key) }
            providers = loaded
            pendingRefills = pendingRefills.filter { active.contains($0.key) }
            for row in loaded {
                guard let old = previous[row.id],
                      QuotaRefill.detected(from: old, to: row, at: currentNow) else { continue }
                if row.id == selectedProvider {
                    onPinnedRefill?(old.headlineRemainingPercent, row.headlineRemainingPercent)
                }
                if popoverVisible { showRefill(old) }
                else { pendingRefills[row.id] = old }
            }
            if !active.contains(selectedProvider), let first = loaded.first {
                selectedProvider = first.id
                expandedProvider = first.id
            }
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

    private func usage(for account: UsageAccount, limits: T3UsageLimits?, now: Date, forceFallback: Bool) -> ProviderUsage {
        var checkedAt = DateParsers.parse(limits?.checkedAt)
        var windows = UsageWindow.applyWeeklyExhaustion(
            UsageWindow.sortT3Order(limits?.windows?.compactMap(\.window) ?? []),
            provider: account.provider,
            checkedAt: checkedAt,
            now: now
        )
        var unavailableMessage = limits?.resolvedUnavailableMessage(hasWindows: !windows.isEmpty)

        if account.id == "antigravity" && windows.isEmpty {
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
            account: account,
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
                if armedProviders.remove(item.id) != nil {
                    fireExplosion(for: item.id)
                }
            } else {
                armedProviders.insert(item.id)
            }
        }
    }

    private func fireExplosion(for provider: String) {
        let triggeredAt = Date()
        explosionTriggers[provider] = triggeredAt
        if let usage = providers.first(where: { $0.id == provider }) {
            onThresholdExplosion?(usage.provider)
        }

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
        if let live = providers.first(where: { $0.id == target }),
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
        let changed: @Sendable () -> Void = { [weak self] in
            Task { @MainActor [weak self] in self?.refresh() }
        }
        watchers = [
            CacheDirectoryWatcher(directory: dir, onChange: changed),
            CacheDirectoryWatcher(directory: dir.deletingLastPathComponent().appendingPathComponent("userdata"),
                                  filenames: ["settings.json"], onChange: changed)
        ]
        watchers.forEach { $0.ensureStarted() }

        // Fallback poll every 10s: catches anything FSEvents missed, keeps the menu bar
        // percentage and reset countdowns fresh, and re-attaches the watcher if needed
        let pollTimer = Timer(timeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.watchers.forEach { $0.ensureStarted() }
                self?.refresh()
            }
        }
        pollTimer.tolerance = 1.0
        RunLoop.main.add(pollTimer, forMode: .common)
        timer = pollTimer
    }
}
