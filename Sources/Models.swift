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

    var clampedPercent: Double {
        min(max(usedPercent, 0), 100)
    }

    var roundedPercent: Int {
        Int(clampedPercent.rounded())
    }

    var remainingPercent: Int {
        max(0, 100 - roundedPercent)
    }

    var shortLabel: String {
        label
            .replacingOccurrences(of: "Claude and GPT models · ", with: "3P · ")
            .replacingOccurrences(of: "Gemini Models · ", with: "Gemini · ")
            .replacingOccurrences(of: "5-hour", with: "5h")
    }

    var resetCountdown: String? {
        guard let resetsAt else { return nil }
        let seconds = Int(resetsAt.timeIntervalSinceNow)
        if seconds <= 0 { return "now" }
        let days = seconds / 86400
        let hours = (seconds % 86400) / 3600
        let mins = (seconds % 3600) / 60
        if days > 0 {
            return "\(days)d \(hours)h"
        }
        if hours > 0 {
            return "\(hours)h \(mins)m"
        }
        return "\(max(1, mins))m"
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

    /// Primary headline window: highest usedPercent, preferring session windows if tied
    var primaryWindow: UsageWindow? {
        windows.max { a, b in
            if abs(a.usedPercent - b.usedPercent) > 0.01 {
                return a.usedPercent < b.usedPercent
            }
            return (a.kind != "session") && (b.kind == "session")
        }
    }

    var headlinePercent: Double {
        primaryWindow?.clampedPercent ?? 0
    }

    var roundedPercent: Int {
        Int(headlinePercent.rounded())
    }

    var remainingPercent: Int {
        max(0, 100 - roundedPercent)
    }

    var resetLabel: String {
        primaryWindow?.resetCountdown ?? "—"
    }

    var isHalfwayOrMore: Bool {
        headlinePercent >= 50.0
    }

    var isCritical: Bool {
        headlinePercent >= 85.0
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
