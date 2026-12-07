import Foundation
import Combine

@MainActor
final class UsageStore: ObservableObject {
    private static let selectedProviderKey = "selectedProvider"
    static let explosionThreshold = 50.0

    @Published private(set) var providers: [ProviderUsage] = []
    @Published private(set) var lastUpdated: Date?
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

    /// Providers whose last known reading was below 50%, i.e. not yet exploded for this quota
    /// cycle. A provider explodes once when it reaches >= 50% and is re-armed only after a real
    /// reading drops back under 50% (quota reset).
    private var armedProviders: Set<ProviderID> = []
    private var simulationToken = 0
    private var timer: Timer?
    private var dirMonitor: DispatchSourceFileSystemObject?
    private var dirFD: Int32 = -1

    private let cacheDir: URL
    /// Runs `agy usage --json` when T3 Code has no Antigravity quota (see AgyUsageFallback)
    private let agyFallback = AgyUsageFallback()

    init() {
        self.cacheDir = FileManager.default.homeDirectoryForCurrentUser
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
        dirMonitor?.cancel()
    }

    var peakUsage: ProviderUsage? {
        effectiveProviders.max { $0.headlinePercent < $1.headlinePercent }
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

    func reload() {
        var loaded: [ProviderUsage] = []

        for provider in ProviderID.allCases {
            let fileURL = cacheDir.appendingPathComponent(provider.cacheFilename)
            if let data = try? Data(contentsOf: fileURL),
               let doc = try? JSONDecoder().decode(T3CacheDocument.self, from: data),
               let limits = doc.usageLimits {
                var windows: [UsageWindow] = (limits.windows ?? []).map { w in
                    UsageWindow(
                        id: w.id,
                        kind: w.kind ?? "session",
                        label: w.label ?? w.id,
                        usedPercent: w.usedPercent ?? 0,
                        resetsAt: DateParsers.parse(w.resetsAt),
                        windowDurationMins: w.windowDurationMins
                    )
                }
                var checkedAt = DateParsers.parse(limits.checkedAt)
                var unavailableMessage = limits.unavailable?.message
                if provider == .antigravity && windows.isEmpty {
                    agyFallback.refreshIfStale { [weak self] in
                        Task { @MainActor [weak self] in self?.reload() }
                    }
                    let fallback = agyFallback.windows
                    if !fallback.isEmpty {
                        windows = fallback
                        checkedAt = agyFallback.checkedAt
                        unavailableMessage = nil
                    }
                }
                let usage = ProviderUsage(
                    provider: provider,
                    windows: windows,
                    checkedAt: checkedAt,
                    isAvailable: !windows.isEmpty,
                    bankedResets: limits.resetCredits?.availableCount,
                    bankedResetsNextExpiry: DateParsers.parse(limits.resetCredits?.nextExpiresAt),
                    unavailableMessage: unavailableMessage
                )
                loaded.append(usage)
            } else {
                loaded.append(ProviderUsage(provider: provider, windows: [], checkedAt: nil, isAvailable: false))
            }
        }

        self.providers = loaded
        self.lastUpdated = Date()

        evaluateThresholds()
    }

    /// Fires the explosion for every provider that went from < 50% to >= 50% since its last
    /// known reading. Unavailable readings (missing / mid-write cache file) are ignored so a
    /// transient read failure can neither re-arm nor trigger a provider.
    private func evaluateThresholds() {
        for item in effectiveProviders where item.isAvailable {
            if item.headlinePercent >= Self.explosionThreshold {
                if armedProviders.remove(item.provider) != nil {
                    fireExplosion(for: item.provider, percent: item.roundedPercent)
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

        // Already at/over 50% for real: replay the blast with the live reading
        if let live = providers.first(where: { $0.provider == target }),
           live.isAvailable, live.headlinePercent >= Self.explosionThreshold {
            fireExplosion(for: target, percent: live.roundedPercent)
            return
        }

        simulatedProvider = target
        simulatedPercent = 52.0
        armedProviders.remove(target)
        fireExplosion(for: target, percent: 52)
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
        // Periodic refresh every 15s (also refreshes countdown timers)
        timer = Timer.scheduledTimer(withTimeInterval: 15.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.reload()
            }
        }

        // File-system watcher on ~/.t3/caches for instant updates
        dirFD = open(cacheDir.path, O_EVTONLY)
        guard dirFD >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: dirFD,
            eventMask: [.write, .rename, .extend],
            queue: DispatchQueue.global(qos: .utility)
        )
        source.setEventHandler { [weak self] in
            Task { @MainActor [weak self] in
                self?.reload()
            }
        }
        source.setCancelHandler { [fd = dirFD] in
            if fd >= 0 { close(fd) }
        }
        source.resume()
        self.dirMonitor = source
    }
}
