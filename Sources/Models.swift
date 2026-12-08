import Foundation

enum ProviderID: String, CaseIterable, Identifiable {
    case antigravity
    case claude
    case gpt

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .antigravity: return "Antigravity"
        case .claude: return "Claude"
        case .gpt: return "GPT"
        }
    }

    var cacheFilename: String {
        switch self {
        case .antigravity: return "antigravity.json"
        case .claude: return "claudeAgent.json"
        case .gpt: return "codex.json"
        }
    }
}

struct UsageWindow: Identifiable, Equatable {
    let id: String
    let kind: String
    let label: String
    let usedPercent: Double
    let resetsAt: Date?
    let windowDurationMins: Int?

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

    var roundedUsedPercent: Int {
        Self.jsRound(clampedUsedPercent)
    }

    var isHalfwayOrMore: Bool {
        clampedUsedPercent >= 50.0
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
            case .antigravity:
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
                resetsAt: effectiveReset,
                windowDurationMins: nil
            )
        }
    }
}

struct ProviderUsage: Identifiable, Equatable {
    let provider: ProviderID
    let windows: [UsageWindow]
    let checkedAt: Date?
    let isAvailable: Bool
    /// Banked resets (only Codex/ChatGPT reports these today via usageLimits.resetCredits)
    var bankedResets: Int? = nil
    var bankedResetsNextExpiry: Date? = nil
    /// Why T3 Code has no quota for this lab, when it says
    var unavailableMessage: String? = nil

    var id: ProviderID { provider }

    /// e.g. "2 resets banked · next expires Dec 12"
    var bankedResetsLabel: String? {
        guard let count = bankedResets else { return nil }
        let noun = count == 1 ? "reset" : "resets"
        var text = "\(count) \(noun) banked"
        if count > 0, let expiry = bankedResetsNextExpiry {
            let f = DateFormatter()
            f.setLocalizedDateFormatFromTemplate("MMM d")
            text += " · next expires \(f.string(from: expiry))"
        }
        return text
    }

    /// Primary headline window: most constrained window (highest usedPercent / lowest remaining),
    /// preferring session windows if tied.
    var primaryWindow: UsageWindow? {
        windows.max { a, b in
            if abs(a.clampedUsedPercent - b.clampedUsedPercent) > 0.01 {
                return a.clampedUsedPercent < b.clampedUsedPercent
            }
            return (a.kind != "session") && (b.kind == "session")
        }
    }

    var headlineUsedPercent: Double {
        primaryWindow?.clampedUsedPercent ?? 0
    }

    var headlineRemainingPercent: Double {
        primaryWindow?.clampedRemainingPercent ?? 100
    }

    var remainingPercent: Int {
        primaryWindow?.remainingPercent ?? 100
    }

    var roundedUsedPercent: Int {
        primaryWindow?.roundedUsedPercent ?? 0
    }

    func resetLabel(relativeTo now: Date = Date()) -> String {
        primaryWindow?.resetCountdown(relativeTo: now) ?? "—"
    }

    var isHalfwayOrMore: Bool {
        headlineUsedPercent >= 50.0
    }

    var isCritical: Bool {
        headlineUsedPercent >= 85.0
    }
}

// MARK: - T3 Code Cache JSON Decoding

struct T3CacheDocument: Decodable {
    let usageLimits: T3UsageLimits?
}

struct T3UsageLimits: Decodable {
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
struct T3Unavailable: Decodable {
    let reason: String?
    let message: String?
}

struct T3ResetCredits: Decodable {
    let availableCount: Int?
    let nextExpiresAt: String?
}

struct T3UsageWindow: Decodable {
    let id: String
    let kind: String?
    let label: String?
    let usedPercent: Double?
    let resetsAt: String?
    let windowDurationMins: Int?
}

enum DateParsers {
    static let isoFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    static let isoPlain: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func parse(_ string: String?) -> Date? {
        guard let string else { return nil }
        return isoFractional.date(from: string) ?? isoPlain.date(from: string)
    }
}
