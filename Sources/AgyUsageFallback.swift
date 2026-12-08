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
    /// Same limits as T3 Code's own probe: 30 s timeout, 256 KiB stdout, 16 KiB stderr.
    static let timeout: TimeInterval = 30
    static let maxStdout = 262_144
    static let maxStderr = 16_384

    struct Snapshot: Sendable {
        var windows: [UsageWindow] = []
        var checkedAt: Date?
    }

    enum ProbeResult: Sendable, Equatable {
        case success([UsageWindow])
        /// agy says the user is signed out, or is too old to have `usage`
        case unavailable
        /// Anything else (timeout, crash, bad output): keep the last good quota, like T3 Code
        case failed
    }

    private let lock = NSLock()
    private var _snapshot = Snapshot()
    private var _lastAttempt: Date?
    private var _lastSuccess: Date?
    private var _running = false

    var snapshot: Snapshot { lock.withLock { _snapshot } }

    /// Starts a background refresh if stale (or if `force` is true and past `manualCooldown`).
    /// `onChange` runs on the main actor when the fallback quota changed.
    func refreshIfStale(force: Bool = false, onChange: @escaping @MainActor @Sendable () -> Void) {
        let now = Date()
        let shouldRun: Bool = lock.withLock {
            if _running { return false }
            if let last = _lastAttempt {
                let minInterval: TimeInterval
                if force {
                    minInterval = Self.manualCooldown
                } else if let success = _lastSuccess, success >= last {
                    minInterval = Self.refreshInterval
                } else {
                    minInterval = Self.retryInterval
                }
                if now.timeIntervalSince(last) < minInterval { return false }
            }
            _running = true
            _lastAttempt = now
            return true
        }
        guard shouldRun else { return }

        DispatchQueue.global(qos: .utility).async { [self] in
            let result = Self.probe()
            let finishedAt = Date()
            // Always runs, so `_running` is cleared whatever the probe returned
            let changed: Bool = lock.withLock {
                _running = false
                switch result {
                case .success(let windows):
                    _snapshot = Snapshot(windows: windows, checkedAt: finishedAt)
                    _lastSuccess = finishedAt
                    return true
                case .unavailable:
                    let had = !_snapshot.windows.isEmpty
                    _snapshot = Snapshot()
                    return had
                case .failed:
                    return false
                }
            }
            if changed {
                Task { @MainActor in onChange() }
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

    static func probe(executable: String? = nil, arguments: [String] = ["usage", "--json"],
                      timeout: TimeInterval = AgyUsageFallback.timeout) -> ProbeResult {
        guard let agy = executable ?? agyPath() else { return .failed }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: agy)
        process.arguments = arguments
        var env = ProcessInfo.processInfo.environment
        env["HOME"] = FileManager.default.homeDirectoryForCurrentUser.path
        process.environment = env
        process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
        process.standardInput = FileHandle.nullDevice
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe
        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }

        let stdout = PipeCollector(outPipe, limit: maxStdout)
        let stderr = PipeCollector(errPipe, limit: maxStderr)
        defer {
            stdout.finish()
            stderr.finish()
        }

        do { try process.run() } catch { return .failed }

        if exited.wait(timeout: .now() + timeout) == .timedOut {
            process.terminate()
            if exited.wait(timeout: .now() + 2) == .timedOut {
                kill(process.processIdentifier, SIGKILL)
                _ = exited.wait(timeout: .now() + 2)
            }
            return .failed
        }
        // agy has exited; a child that inherited its stdout must not keep us waiting
        let drainDeadline = DispatchTime.now() + 1
        _ = stdout.done.wait(timeout: drainDeadline)
        _ = stderr.done.wait(timeout: drainDeadline)

        if process.terminationStatus == 0 {
            guard let data = stdout.data, let windows = parse(data) else { return .failed }
            return .success(windows)
        }
        let message = String(decoding: stderr.data ?? Data(), as: UTF8.self)
        if message.range(of: "please sign in", options: .caseInsensitive) != nil
            || message.contains("unexpected argument \"usage\"") {
            return .unavailable
        }
        return .failed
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
                let (kind, windowLabel): (String, String?) = {
                    switch bucket.window {
                    case "5h": return ("session", "5-hour")
                    case "weekly": return ("weekly", "Weekly")
                    default: return ("other", nil)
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
                    resetsAt: resetsAt
                ))
            }
        }
        return windows.isEmpty ? nil : UsageWindow.sortT3Order(windows)
    }
}

/// Drains one pipe without blocking, keeping at most `limit` bytes. Output past the limit
/// marks the result invalid (`data == nil`) but is still drained so the child never stalls.
private final class PipeCollector: @unchecked Sendable {
    let done = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    private let handle: FileHandle
    private let limit: Int
    private var buffer = Data()
    private var overflowed = false
    private var finished = false

    init(_ pipe: Pipe, limit: Int) {
        self.handle = pipe.fileHandleForReading
        self.limit = limit
        handle.readabilityHandler = { [weak self] h in
            guard let self else { return }
            var chunk = [UInt8](repeating: 0, count: 16_384)
            let n = read(h.fileDescriptor, &chunk, chunk.count)
            if n > 0 {
                append(chunk[0..<n])
            } else if n == 0 || (errno != EAGAIN && errno != EINTR) {
                finish()
            }
        }
    }

    var data: Data? { lock.withLock { overflowed ? nil : buffer } }

    private func append(_ bytes: ArraySlice<UInt8>) {
        lock.withLock {
            if overflowed || buffer.count + bytes.count > limit {
                overflowed = true
            } else {
                buffer.append(contentsOf: bytes)
            }
        }
    }

    /// Stops reading and closes the pipe. Safe to call more than once.
    func finish() {
        let first: Bool = lock.withLock {
            defer { finished = true }
            return !finished
        }
        guard first else { return }
        handle.readabilityHandler = nil
        try? handle.close()
        done.signal()
    }
}
