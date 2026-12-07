import Foundation

/// Fallback for Antigravity quota when T3 Code's cache has none.
///
/// T3 Code reads Antigravity limits by running `agy usage --json` with a private HOME and
/// a copied token file. When agy keeps its login in the macOS keychain instead of a file,
/// that probe can't sign in and T3 caches "Sign in with Google to see Antigravity limits."
/// Running `agy usage --json` with the user's real HOME still works, so Usage Bar does that
/// itself (at most every 5 minutes, only while T3 has no Antigravity windows).
final class AgyUsageFallback: @unchecked Sendable {
    static let refreshInterval: TimeInterval = 300

    private let lock = NSLock()
    private var _windows: [UsageWindow] = []
    private var _checkedAt: Date?
    private var _lastAttempt: Date?
    private var _running = false

    var windows: [UsageWindow] { lock.withLock { _windows } }
    var checkedAt: Date? { lock.withLock { _checkedAt } }

    /// Starts a background refresh if the last one is older than `refreshInterval`.
    /// `completion` runs on the main queue when new data arrives.
    func refreshIfStale(completion: @escaping @Sendable () -> Void) {
        let shouldRun: Bool = lock.withLock {
            if _running { return false }
            if let last = _lastAttempt, Date().timeIntervalSince(last) < Self.refreshInterval { return false }
            _running = true
            _lastAttempt = Date()
            return true
        }
        guard shouldRun else { return }

        DispatchQueue.global(qos: .utility).async { [self] in
            let result = Self.fetch()
            lock.withLock {
                _running = false
                if let result {
                    _windows = result
                    _checkedAt = Date()
                }
            }
            if result != nil {
                DispatchQueue.main.async { completion() }
            }
        }
    }

    // MARK: - Running agy

    private static func agyPath() -> String? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = [
            "\(home)/.local/bin/agy",
            "/opt/homebrew/bin/agy",
            "/usr/local/bin/agy",
        ]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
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

        // 30 second timeout, like T3 Code's own probe
        let deadline = DispatchTime.now() + 30
        let done = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in done.signal() }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        if done.wait(timeout: deadline) == .timedOut {
            process.terminate()
            return nil
        }
        guard process.terminationStatus == 0 else { return nil }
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
                let (kind, label, mins): (String, String?, Int?) = {
                    switch bucket.window {
                    case "5h": return ("session", "5-hour", 300)
                    case "weekly": return ("weekly", "Weekly", 10080)
                    default: return ("other", nil, nil)
                    }
                }()
                var resetsAt = DateParsers.parse(bucket.reset_time)
                if let r = resetsAt, r.timeIntervalSince1970 <= 0 { resetsAt = nil }
                let groupName = group.name?.trimmingCharacters(in: .whitespaces)
                windows.append(UsageWindow(
                    id: bucket.id,
                    kind: kind,
                    label: "\((groupName?.isEmpty == false ? groupName! : "Antigravity")) · \(label ?? bucket.name ?? "Quota")",
                    usedPercent: min(max((1 - fraction) * 100, 0), 100),
                    resetsAt: resetsAt,
                    windowDurationMins: mins
                ))
            }
        }
        return windows.isEmpty ? nil : windows
    }
}
