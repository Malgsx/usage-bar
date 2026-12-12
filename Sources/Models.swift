import Foundation

enum ProviderID: Hashable, Identifiable, Sendable {
    case antigravity
    case claude
    case gpt
    case cursor
    case other(String)

    static let coreProviders: [ProviderID] = [.antigravity, .claude, .gpt]

    init(driver: String) {
        switch driver {
        case "antigravity": self = .antigravity
        case "claudeAgent": self = .claude
        case "codex": self = .gpt
        case "cursor": self = .cursor
        default: self = .other(driver)
        }
    }

    init?(legacyRawValue: String) {
        switch legacyRawValue {
        case "antigravity": self = .antigravity
        case "claude": self = .claude
        case "gpt": self = .gpt
        case "cursor": self = .cursor
        default: return nil
        }
    }

    var id: String { driver }

    var displayName: String {
        switch self {
        case .antigravity: return "Antigravity"
        case .claude: return "Claude"
        case .gpt: return "GPT"
        case .cursor: return "Cursor"
        case .other(let name):
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let first = trimmed.first else { return "Provider" }
            return first.uppercased() + trimmed.dropFirst()
        }
    }

    var driver: String {
        switch self {
        case .antigravity: return "antigravity"
        case .claude: return "claudeAgent"
        case .gpt: return "codex"
        case .cursor: return "cursor"
        case .other(let name): return name
        }
    }
}

/// T3 keys each quota cache by instance ID. Labels can change without changing the pin.
struct UsageAccount: Equatable, Sendable {
    let id: String
    let provider: ProviderID
    let displayName: String

    struct Instance: Decodable, Sendable {
        let driver: String?
        let displayName: String?
        let enabled: Bool?
    }

    private struct Settings: Decodable {
        let providerInstances: [String: Instance]?
    }

    static func decodeInstances(settings: Data?) throws -> [String: Instance] {
        try settings.flatMap {
            try JSONDecoder().decode(Settings.self, from: $0).providerInstances
        } ?? [:]
    }

    static func accounts(settings: Data?) throws -> [UsageAccount] {
        let instances = try decodeInstances(settings: settings)
        return coreAccounts(instances: instances)
    }

    static func coreAccounts(instances: [String: Instance]) -> [UsageAccount] {
        let coreDrivers = Set(ProviderID.coreProviders.map(\.driver))
        let raw = ProviderID.coreProviders.flatMap { provider -> [UsageAccount] in
            let driver = provider.driver
            var ids = instances.keys.filter { id in
                instances[id]?.driver == driver && !id.isEmpty && !id.contains("/") &&
                    !coreDrivers.contains(id)
            }.sorted()
            ids.insert(driver, at: 0)
            ids.removeAll { instances[$0]?.enabled == false }
            return ids.map { id in
                let label = instances[id]?.displayName?.trimmingCharacters(in: .whitespacesAndNewlines)
                let name = (label?.isEmpty == false ? label! : provider.displayName)
                return UsageAccount(id: id, provider: provider, displayName: name)
            }
        }
        return disambiguate(raw)
    }

    static func disambiguate(_ accounts: [UsageAccount]) -> [UsageAccount] {
        let counts = Dictionary(accounts.map { ($0.displayName, 1) }, uniquingKeysWith: +)
        return accounts.map { account in
            guard (counts[account.displayName] ?? 0) > 1 else { return account }
            return UsageAccount(id: account.id, provider: account.provider,
                                displayName: "\(account.displayName) · \(account.id)")
        }
    }
}

struct UsageWindow: Identifiable, Equatable, Sendable {
    let id: String
    let kind: String
    let label: String
    let usedPercent: Double
    let resetsAt: Date?

    /// Matches JavaScript `Math.round(x)` for non-negative finite values (ties round toward +infinity).
    static func jsRound(_ value: Double) -> Int {
        guard value.isFinite else { return 0 }
        return Int(floor(value + 0.5))
    }

    var clampedUsedPercent: Double {
        guard usedPercent.isFinite else { return 0 }
        return min(max(usedPercent, 0), 100)
    }

    var clampedRemainingPercent: Double {
        max(0, min(100, 100.0 - clampedUsedPercent))
    }

    /// Matches T3 Code's `Math.round(100 - Math.max(0, Math.min(100, window.usedPercent)))`.
    var remainingPercent: Int {
        Self.jsRound(clampedRemainingPercent)
    }

    /// Halfway styling and the 50% explosion follow the displayed number (50% left or less).
    var isHalfwayOrMore: Bool {
        remainingPercent <= 50
    }

    var isCritical: Bool {
        clampedUsedPercent >= 85.0
    }

    /// Matches T3 Code's reset countdown formatting (`yb` + `Ge`).
    func resetCountdown(relativeTo now: Date = Date()) -> String? {
        guard let resetsAt else { return nil }
        let remaining = resetsAt.timeIntervalSince(now)
        if remaining <= 0 { return "now" }
        if remaining < 60 { return "<1m" }
        let totalSeconds = Int(floor(remaining))
        let days = totalSeconds / 86_400
        let hours = (totalSeconds % 86_400) / 3_600
        let mins = (totalSeconds % 3_600) / 60
        if days > 0 {
            return "\(days)d \(hours)h"
        }
        if hours > 0 {
            return "\(hours)h \(mins)m"
        }
        return "\(mins)m"
    }

    /// Matches T3 Code's `sortWindows` (`session`, `weekly`, `monthly`, `other`, then by `id`).
    static func sortT3Order(_ windows: [UsageWindow]) -> [UsageWindow] {
        func kindOrder(_ kind: String) -> Int {
            switch kind {
            case "session": return 0
            case "weekly": return 1
            case "monthly": return 2
            default: return 3
            }
        }
        return windows.sorted { lhs, rhs in
            let lo = kindOrder(lhs.kind)
            let ro = kindOrder(rhs.kind)
            if lo != ro { return lo < ro }
            return lhs.id.localizedCompare(rhs.id) == .orderedAscending
        }
    }

    /// Matches T3 Code's weekly-exhaustion override (`lb`): when a Claude or Codex weekly
    /// window is exhausted (100% used), its session window is also shown as 0% left and
    /// inherits the weekly reset time when the session would otherwise reset earlier.
    static func applyWeeklyExhaustion(
        _ windows: [UsageWindow],
        provider: ProviderID,
        checkedAt: Date?,
        now: Date = Date()
    ) -> [UsageWindow] {
        let blockingWeekly: UsageWindow? = {
            switch provider {
            case .claude:
                return windows.first { $0.id == "seven_day" && $0.clampedUsedPercent >= 100 }
            case .gpt:
                return windows.first { $0.kind == "weekly" && $0.clampedUsedPercent >= 100 }
            case .antigravity, .cursor, .other:
                return nil
            }
        }()

        guard let weekly = blockingWeekly else { return windows }
        let baseline = max(now, checkedAt ?? .distantPast)

        return windows.map { w in
            guard w.kind == "session" else { return w }
            var effectiveReset: Date? = nil
            if let weeklyReset = weekly.resetsAt,
               let sessionReset = w.resetsAt,
               weeklyReset > baseline,
               sessionReset > baseline {
                if sessionReset <= weeklyReset {
                    effectiveReset = weeklyReset
                } else if w.clampedUsedPercent >= 100 {
                    effectiveReset = sessionReset
                } else {
                    effectiveReset = weeklyReset
                }
            }
            return UsageWindow(
                id: w.id,
                kind: w.kind,
                label: w.label,
                usedPercent: 100,
                resetsAt: effectiveReset
            )
        }
    }
}

struct ProviderUsage: Identifiable, Equatable, Sendable {
    let account: UsageAccount
    var provider: ProviderID { account.provider }
    let windows: [UsageWindow]
    let checkedAt: Date?
    let isAvailable: Bool
    /// Banked resets (only Codex/ChatGPT reports these today via usageLimits.resetCredits)
    var bankedResets: Int? = nil
    var bankedResetsNextExpiry: Date? = nil
    /// Why T3 Code has no quota for this lab, when it says
    var unavailableMessage: String? = nil

    var id: String { account.id }

    /// e.g. "2 resets banked · next expires Dec 12"
    var bankedResetsLabel: String? {
        guard let count = bankedResets else { return nil }
        let noun = count == 1 ? "reset" : "resets"
        var text = "\(count) \(noun) banked"
        if count > 0, let expiry = bankedResetsNextExpiry {
            text += " · next expires \(expiry.formatted(.dateTime.month(.abbreviated).day()))"
        }
        return text
    }

    /// Primary headline window: most constrained window (highest clamped usedPercent),
    /// preferring a session window on an exact tie.
    var primaryWindow: UsageWindow? {
        windows.max { a, b in
            if a.clampedUsedPercent != b.clampedUsedPercent {
                return a.clampedUsedPercent < b.clampedUsedPercent
            }
            return a.kind != "session" && b.kind == "session"
        }
    }

    var headlineRemainingPercent: Double {
        primaryWindow?.clampedRemainingPercent ?? 100
    }

    var remainingPercent: Int {
        primaryWindow?.remainingPercent ?? 100
    }

    func resetLabel(relativeTo now: Date = Date()) -> String {
        primaryWindow?.resetCountdown(relativeTo: now) ?? "—"
    }

    var isHalfwayOrMore: Bool {
        primaryWindow?.isHalfwayOrMore ?? false
    }

    var isCritical: Bool {
        primaryWindow?.isCritical ?? false
    }
}

// MARK: - T3 Code Cache JSON Decoding

struct T3CacheDocument: Decodable, Sendable {
    let driver: String?
    let displayName: String?
    let enabled: Bool?
    let usageLimits: T3UsageLimits?
}

extension T3UsageLimits {
    /// True when T3 Code reports actual quota windows or an access prompt for this provider.
    var offersUsage: Bool {
        if needsUsageAccess == true { return true }
        return windows?.contains(where: { $0.window != nil }) == true
    }
}

struct T3UsageLimits: Decodable, Sendable {
    let checkedAt: String?
    let windows: [T3UsageWindow]?
    let resetCredits: T3ResetCredits?
    let unavailable: T3Unavailable?
    let needsUsageAccess: Bool?

    /// Matches T3 Code's unavailable message priority (`Ue` in UsageAccessDialog).
    func resolvedUnavailableMessage(hasWindows: Bool) -> String? {
        if needsUsageAccess == true {
            return "Allow usage access to show this agent's limits."
        }
        if unavailable?.reason == "unsupported" {
            return unavailable?.message ?? "This account has no subscription limits."
        }
        if unavailable?.reason == "probeFailed" {
            return unavailable?.message ?? "Could not read limits."
        }
        if !hasWindows {
            return "No limits reported."
        }
        return nil
    }
}

/// T3 Code's explanation when it can't read a provider's limits
/// (for example "Sign in with Google to see Antigravity limits.")
struct T3Unavailable: Decodable, Sendable {
    let reason: String?
    let message: String?
}

struct T3ResetCredits: Decodable, Sendable {
    let availableCount: Int?
    let nextExpiresAt: String?
}

/// One cache window, decoded on its own so a malformed element never discards the valid
/// ones. Like T3 Code's schema, a window needs an id, a recognized kind and a numeric
/// usedPercent; anything else decodes to `window == nil` and is skipped.
struct T3UsageWindow: Decodable, Sendable {
    let window: UsageWindow?

    private struct Raw: Decodable {
        let id: String
        let kind: String
        let label: String?
        let usedPercent: Double
        let resetsAt: String?
    }

    private static let kinds: Set<String> = ["session", "weekly", "monthly", "other"]

    init(from decoder: Decoder) {
        guard let raw = try? Raw(from: decoder),
              !raw.id.isEmpty,
              Self.kinds.contains(raw.kind),
              raw.usedPercent.isFinite else {
            window = nil
            return
        }
        window = UsageWindow(
            id: raw.id,
            kind: raw.kind,
            label: raw.label.flatMap { $0.isEmpty ? nil : $0 } ?? raw.id,
            usedPercent: raw.usedPercent,
            resetsAt: DateParsers.parse(raw.resetsAt)
        )
    }
}

/// Value-type ISO 8601 parsing (thread-safe, unlike shared ISO8601DateFormatter instances).
enum DateParsers {
    private static let fractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private static let plain = Date.ISO8601FormatStyle()

    static func parse(_ string: String?) -> Date? {
        guard let string else { return nil }
        return (try? fractional.parse(string)) ?? (try? plain.parse(string))
    }
}

/// A credit can expire without being spent. Require both a debit and restored quota.
struct QuotaRefill: Equatable {
    let previous: ProviderUsage
    let started: Date

    static func detected(from old: ProviderUsage, to new: ProviderUsage, at now: Date) -> Bool {
        guard old.id == new.id, old.isAvailable, new.isAvailable,
              let before = old.bankedResets, let after = new.bankedResets, after < before,
              (old.bankedResetsNextExpiry ?? .distantFuture) > now else { return false }
        return new.windows.contains { window in
            old.windows.contains { $0.id == window.id && $0.remainingPercent < window.remainingPercent }
        }
    }
}
