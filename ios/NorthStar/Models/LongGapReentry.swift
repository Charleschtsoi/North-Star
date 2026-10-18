import Foundation

/// Content for the long-gap episodic re-entry sheet (NS-71).
///
/// Today-only: identity + warm welcome + primary CTA. No catch-up bullets,
/// no missed-day counts, no streak chrome.
struct LongGapReentryContent: Equatable, Sendable {
    /// 日主·命宮 (or single-system) identity line.
    let identityLine: String
    /// Warm philosophical welcome (繁中 primary).
    let welcome: String
    /// Today's guidance headline — anticipation of *today*, not a backlog.
    let todaySummary: String
    /// Local day key for this return.
    let returnDayKey: String
    /// Silence gap in local days (analytics only; never shown as "missed N").
    let silenceDays: Int
    /// Day key of the last available daily card (optional secondary).
    let lastAvailableDayKey: String?
}

/// Builds long-gap episodic copy (NS-71) — agency, no FOMO.
enum LongGapReentryCopy {
    /// Ethical ban fragments — fear FOMO / missed-day guilt (NS-71 / NS-51).
    static let bannedFragments: [String] = [
        "斷簽",
        "破功",
        "錯過運勢",
        "你又缺席",
        "你沒來",
        "missed critical",
        "broken streak",
        "streak broken",
        "you missed",
        "趕緊回來",
        "再不回來",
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
        lastAvailableDayKey: String?,
        language: AppPreferencesStore.Language = .zhHant
    ) -> LongGapReentryContent {
        let identity = identityLine.trimmingCharacters(in: .whitespacesAndNewlines)
        let summary = guidance.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        let welcome: String
        if language == .en {
            welcome = identity.isEmpty
                ? "Weeks can pass. Today still meets you where you are."
                : "\(identity) — weeks can pass. Today still meets you where you are."
        } else {
            welcome = identity.isEmpty
                ? "離開多久都沒關係。今天，仍從此刻開始。"
                : "\(identity)——離開多久都沒關係。今天，仍從此刻開始。"
        }
        return LongGapReentryContent(
            identityLine: identity.isEmpty
                ? (language == .en ? "北辰" : "北辰")
                : identity,
            welcome: welcome,
            todaySummary: summary.isEmpty
                ? (language == .en ? "Today's guidance is ready." : "今天的指引已就緒。")
                : summary,
            returnDayKey: returnDayKey,
            silenceDays: silenceDays,
            lastAvailableDayKey: lastAvailableDayKey
        )
    }

    enum Keys {
        static let title = "long_gap_reentry.title"
        static let primaryCTA = "long_gap_reentry.primary_cta"
        static let secondaryCTA = "long_gap_reentry.secondary_cta"
        static let lastCardTitle = "long_gap_reentry.last_card_title"
        static let lastCardClose = "long_gap_reentry.last_card_close"
    }

    private static let zhHant: [String: String] = [
        Keys.title: "又見面了",
        Keys.primaryCTA: "看看今天",
        Keys.secondaryCTA: "想回顧最近一次？",
        Keys.lastCardTitle: "最近一次",
        Keys.lastCardClose: "關閉",
    ]

    private static let en: [String: String] = [
        Keys.title: "You're here again",
        Keys.primaryCTA: "See today",
        Keys.secondaryCTA: "Glance at the last one?",
        Keys.lastCardTitle: "Last available",
        Keys.lastCardClose: "Close",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }
}
