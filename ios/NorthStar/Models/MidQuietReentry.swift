import Foundation

/// Content for the mid-quiet 「今天就好」 re-entry sheet (NS-139).
///
/// Warm one-line welcome + today only. No catch-up bullets, no missed-day
/// counts, no NS-71 long-chapter framing, no streak chrome.
struct MidQuietReentryContent: Equatable, Sendable {
    /// 日主·命宮 (or single-system) identity line.
    let identityLine: String
    /// Kind welcome affirming return without quantifying absence (繁中 primary).
    let welcome: String
    /// Today's guidance headline — anticipation of *today*, not a backlog.
    let todaySummary: String
    /// Local day key for this return episode.
    let returnDayKey: String
    /// Silence gap in local days (analytics only; never shown as "left N days").
    let silenceDays: Int
}

/// Builds mid-quiet 「今天就好」 copy (NS-139) — agency, no FOMO / homework.
enum MidQuietReentryCopy {
    /// Ethical ban fragments — absence guilt / catch-up homework / FOMO (NS-139 / NS-51).
    static let bannedFragments: [String] = [
        "你已離開",
        "離開了",
        "離開 N 天",
        "錯過了",
        "斷簽",
        "破功",
        "錯過運勢",
        "趕緊補上",
        "補課",
        "新篇章",
        "新的一季",
        "missed critical",
        "broken streak",
        "streak broken",
        "you left",
        "days away",
        "catch up",
        "new season",
        "long chapter",
    ]

    static func containsBanned(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return bannedFragments.contains { fragment in
            if fragment.allSatisfy(\.isASCII) {
                return lowered.contains(fragment.lowercased())
            }
            return text.contains(fragment)
        }
    }

    static func build(
        identityLine: String,
        guidance: DailyGuidance,
        silenceDays: Int,
        returnDayKey: String,
        language: AppPreferencesStore.Language = .zhHant
    ) -> MidQuietReentryContent {
        let identity = identityLine.trimmingCharacters(in: .whitespacesAndNewlines)
        let summary = guidance.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        let welcome: String
        if language == .en {
            welcome = "Welcome back. Today's guidance is here."
        } else {
            welcome = "歡迎回來。今天的指引在這裡。"
        }
        return MidQuietReentryContent(
            identityLine: identity.isEmpty ? Brand.appName : identity,
            welcome: welcome,
            todaySummary: summary.isEmpty
                ? (language == .en ? "Today's guidance is ready." : "今天的指引已就緒。")
                : summary,
            returnDayKey: returnDayKey,
            silenceDays: silenceDays
        )
    }

    enum Keys {
        static let title = "mid_quiet_reentry.title"
        static let primaryCTA = "mid_quiet_reentry.primary_cta"
        static let secondaryCTA = "mid_quiet_reentry.secondary_cta"
    }

    private static let zhHant: [String: String] = [
        Keys.title: "今天就好",
        Keys.primaryCTA: "今日指引",
        Keys.secondaryCTA: "稍後",
    ]

    private static let en: [String: String] = [
        Keys.title: "Today is enough",
        Keys.primaryCTA: "Today's guidance",
        Keys.secondaryCTA: "Later",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }
}
