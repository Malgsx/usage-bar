import Foundation

/// Fallback for Antigravity quota when T3 Code's cache has none.
///
/// T3 Code reads Antigravity limits by running `agy usage --json` with a private HOME and
/// a copied token file. When agy keeps its login in the macOS keychain instead of a file,
/// that probe can't sign in and T3 caches "Sign in with Google to see Antigravity limits."
/// Running `agy usage --json` with the user's real HOME still works, so Usage Bar does that
/// itself on T3 Code's cadence (every 5 minutes, retrying after 30s on failure, or on manual
/// refresh with a 15s cooldown, only while T3 has no Antigravity windows).
final class AgyUsageFallback: @unchecked Sendable {
    /// Matches T3 Code's `USAGE_REFRESH_INTERVAL_MS` (5 minutes).
    static let refreshInterval: TimeInterval = 300
    /// Matches T3 Code's `FAILED_CHECK_RECHECK_DELAY` (30 seconds).
    static let retryInterval: TimeInterval = 30
    /// Minimum cooldown for explicit manual refresh so `agy` is never hammered.
    static let manualCooldown: TimeInterval = 15

    private let lock = NSLock()
    private var _windows: [UsageWindow] = []
    private var _checkedAt: Date?
    private var _lastAttempt: Date?
    private var _lastSuccess: Date?
    private var _running = false

    var windows: [UsageWindow] { lock.withLock { _windows } }
    var checkedAt: Date? { lock.withLock { _checkedAt } }

    /// Starts a background refresh if stale (or if `force` is true and past `manualCooldown`).
    /// `completion` runs on the main queue when new data arrives.
    func refreshIfStale(force: Bool = false, completion: @escaping @Sendable () -> Void) {
        let now = Date()
        let shouldRun: Bool = lock.withLock {
            if _running { return false }
            if force {
                if let last = _lastAttempt, now.timeIntervalSince(last) < Self.manualCooldown {
                    return false
                }
            } else if let lastAttempt = _lastAttempt {
                let minInterval = (_lastSuccess != nil && _lastSuccess! >= lastAttempt)
                    ? Self.refreshInterval
                    : Self.retryInterval
                if now.timeIntervalSince(lastAttempt) < minInterval {
                    return false
                }
            }
            _running = true
            _lastAttempt = now
            return true
        }
        guard shouldRun else { return }

        DispatchQueue.global(qos: .utility).async { [self] in
            let result = Self.fetch()
            let finishedAt = Date()
            lock.withLock {
                _running = false
                if let result {
                    _windows = result
                    _checkedAt = finishedAt
                    _lastSuccess = finishedAt
                }
            }
            if result != nil {
                DispatchQueue.main.async { completion() }
            }
        }
    }

    // MARK: - Running agy

    private static func agyPath() -> String? {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        var candidates: [String] = [
            "\(home)/.local/bin/agy",
            "/opt/homebrew/bin/agy",
            "/usr/local/bin/agy",
            "/Applications/Antigravity.app/Contents/Resources/app/bin/agy",
            "\(home)/Applications/Antigravity.app/Contents/Resources/app/bin/agy",
        ]
        if let pathEnv = ProcessInfo.processInfo.environment["PATH"] {
            for dir in pathEnv.split(separator: ":") {
                let candidate = "\(dir)/agy"
                if !candidates.contains(candidate) {
                    candidates.append(candidate)
                }
            }
        }
        return candidates.first { fm.isExecutableFile(atPath: $0) }
    }

    private static func fetch() -> [UsageWindow]? {
        guard let agy = agyPath() else { return nil }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: agy)
        process.arguments = ["usage", "--json"]
        var env = ProcessInfo.processInfo.environment
        env["HOME"] = FileManager.default.homeDirectoryForCurrentUser.path
        process.environment = env
        process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
        let out = Pipe()
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice

        do { try process.run() } catch { return nil }

        // 30 second timeout, like T3 Code's own probe, armed before reading stdout so a hung
        // CLI cannot block forever.
        let timedOutLock = NSLock()
        var didTimeOut = false
        let timeoutWork = DispatchWorkItem {
            timedOutLock.withLock { didTimeOut = true }
            if process.isRunning {
                process.terminate()
            }
        }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 30, execute: timeoutWork)

        let data = out.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        timeoutWork.cancel()

        let timedOut = timedOutLock.withLock { didTimeOut }
        guard !timedOut, process.terminationStatus == 0 else { return nil }
        return parse(data)
    }

    // MARK: - Parsing (mirrors T3 Code's antigravityUsageOutputToLimits)

    private struct Output: Decodable {
        let status: String
        let command: Command?
        struct Command: Decodable { let data: DataBody? }
        struct DataBody: Decodable { let groups: [Group]? }
        struct Group: Decodable { let name: String?; let buckets: [Bucket]? }
        struct Bucket: Decodable {
            let id: String
            let name: String?
            let window: String?
            let remaining_fraction: Double?
            let reset_time: String?
        }
    }

    static func parse(_ data: Data) -> [UsageWindow]? {
        guard let output = try? JSONDecoder().decode(Output.self, from: data),
              output.status == "SUCCESS" else { return nil }

        var windows: [UsageWindow] = []
        for group in output.command?.data?.groups ?? [] {
            for bucket in group.buckets ?? [] {
                guard let fraction = bucket.remaining_fraction, fraction.isFinite else { continue }
                let (kind, windowLabel, mins): (String, String?, Int?) = {
                    switch bucket.window {
                    case "5h": return ("session", "5-hour", 300)
                    case "weekly": return ("weekly", "Weekly", 10080)
                    default: return ("other", nil, nil)
                    }
                }()
                var resetsAt = DateParsers.parse(bucket.reset_time)
                if let r = resetsAt, r.timeIntervalSince1970 <= 0 { resetsAt = nil }
                let groupName = group.name?.trimmingCharacters(in: .whitespacesAndNewlines)
                let bucketName = bucket.name?.trimmingCharacters(in: .whitespacesAndNewlines)
                let prefix = (groupName?.isEmpty == false) ? groupName! : "Antigravity"
                let suffix = windowLabel ?? ((bucketName?.isEmpty == false) ? bucketName! : "Quota")
                windows.append(UsageWindow(
                    id: bucket.id,
                    kind: kind,
                    label: "\(prefix) · \(suffix)",
                    usedPercent: min(max((1 - fraction) * 100, 0), 100),
                    resetsAt: resetsAt,
                    windowDurationMins: mins
                ))
            }
        }
        return windows.isEmpty ? nil : UsageWindow.sortT3Order(windows)
    }
}
