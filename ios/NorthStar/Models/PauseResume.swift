import Foundation

/// Content for the post-Pause 「暫停結束」 resume sheet (NS-124).
///
/// Affirms intentional rest as healthy agency, then points at *today's*
/// guidance only. No catch-up bullets, no missed-day counts, no streak chrome.
struct PauseResumeContent: Equatable, Sendable {
    /// 日主·命宮 (or brand) identity line.
    let identityLine: String
    /// Warm sentence affirming the Pause as chosen rest (繁中 primary).
    let welcome: String
    /// Today's guidance headline — anticipation of *today*, not a backlog.
    let todaySummary: String
    /// Local day key for this return.
    let returnDayKey: String
}

/// Builds post-Pause resume copy (NS-124) — agency, never guilt.
enum PauseResumeCopy {
    /// Ethical ban fragments — shame / FOMO / missed-fate (NS-124 / NS-51).
    static let bannedFragments: [String] = [
        "斷簽",
        "破功",
        "錯過命運",
        "錯過運勢",
        "你又缺席",
        "你沒來",
        "missed fate",
        "missed critical",
        "broken streak",
        "streak broken",
        "you missed",
        "趕緊回來",
        "再不回來",
        "暫停會錯過",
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
        returnDayKey: String,
        language: AppPreferencesStore.Language = .zhHant
    ) -> PauseResumeContent {
        let identity = identityLine.trimmingCharacters(in: .whitespacesAndNewlines)
        let summary = guidance.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        let welcome: String
        if language == .en {
            welcome = "Pause ended. Today's guidance is here — rest was a choice, not a miss."
        } else {
            welcome = "暫停結束了。今天的指引在這裡——休息是你的選擇，不是缺席。"
        }
        return PauseResumeContent(
            identityLine: identity.isEmpty ? Brand.appName : identity,
            welcome: welcome,
            todaySummary: summary.isEmpty
                ? (language == .en ? "Today's guidance is ready." : "今天的指引已就緒。")
                : summary,
            returnDayKey: returnDayKey
        )
    }

    enum Keys {
        static let title = "pause_resume.title"
        static let primaryCTA = "pause_resume.primary_cta"
        static let secondaryCTA = "pause_resume.secondary_cta"
    }

    private static let zhHant: [String: String] = [
        Keys.title: "暫停結束 · 歡迎回來",
        Keys.primaryCTA: "今日指引",
        Keys.secondaryCTA: "稍後",
    ]

    private static let en: [String: String] = [
        Keys.title: "Pause ended · welcome back",
        Keys.primaryCTA: "Today's guidance",
        Keys.secondaryCTA: "Later",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }
}
