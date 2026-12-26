import Foundation

/// NS-151 — 「為何要選曆法」 why-first framing (西曆 / 農曆 + 閏月 honesty).
///
/// Shared copy for the onboarding birth-date step so the ask stays about the
/// record the user holds — never fear copy about “wrong calendar ruins destiny”.
enum OnboardingCalendarWhy {
    /// Onboarding date step index (Splash=0 · Welcome=1 · Date=2).
    static let onboardingStepIndex = 2

    /// Title — 繁中 primary.
    static let titleZh = "為何要選曆法"
    /// Title — English secondary.
    static let titleEn = "Why pick a calendar"

    /// Why-first subtitle (繁中) — Notion AC framing.
    static let whyZh = "依你戶籍／出生證明上的紀錄選"
    /// Why-first subtitle (EN).
    static let whyEn = "Choose the calendar on your household or birth record."

    /// Soft 立春 callout — one breath; never blocks continue.
    static let lichunNoteZh = "八字年柱以立春為界，可能與生肖年直覺不同"
    static let lichunNoteEn =
        "BaZi year pillars flip at 立春 — that can differ from the zodiac-year intuition."

    /// Optional expand body (still calm; not a lecture wall).
    static let lichunMoreZh =
        "排盤用節氣換年，不是農曆新年。系統會換算；你不必手算。農曆月不是月柱。"
    static let lichunMoreEn =
        "Pillars follow solar terms, not Lunar New Year. The app converts for you — a lunar month is not the month pillar."

    /// Expand / collapse labels.
    static let expandZh = "了解更多"
    static let expandEn = "Learn more"
    static let collapseZh = "收合"
    static let collapseEn = "Show less"

    /// Remap confirm when switching systems would change the displayed day.
    static let remapConfirmTitleZh = "改用另一種曆法？"
    static let remapConfirmTitleEn = "Switch calendar?"
    static let remapConfirmCancelZh = "取消"
    static let remapConfirmCancelEn = "Cancel"
    static let remapConfirmOKZh = "改為顯示"
    static let remapConfirmOKEn = "Update display"

    /// Banned fear / destiny-ruin fragments (must never appear in UI copy).
    static let bannedFragments: [String] = [
        "錯曆毀命運",
        "選錯曆法會毀",
        "錯盤",
        "毀一生",
        "大凶",
        "命運已定",
        "wrong calendar ruins",
        "destroys destiny",
    ]

    static func title(language: AppPreferencesStore.Language = .zhHant) -> String {
        language == .en ? titleEn : titleZh
    }

    static func why(language: AppPreferencesStore.Language = .zhHant) -> String {
        language == .en ? whyEn : whyZh
    }

    static func lichunNote(language: AppPreferencesStore.Language = .zhHant) -> String {
        language == .en ? lichunNoteEn : lichunNoteZh
    }

    static func lichunMore(language: AppPreferencesStore.Language = .zhHant) -> String {
        language == .en ? lichunMoreEn : lichunMoreZh
    }

    static func expandLabel(language: AppPreferencesStore.Language = .zhHant) -> String {
        language == .en ? expandEn : expandZh
    }

    static func collapseLabel(language: AppPreferencesStore.Language = .zhHant) -> String {
        language == .en ? collapseEn : collapseZh
    }

    static func isCopySafe(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return !bannedFragments.contains { fragment in
            if fragment.lowercased() != fragment {
                return text.contains(fragment)
            }
            return lowered.contains(fragment)
        }
    }

    /// VoiceOver summary for calendar system + leap state.
    static func accessibilitySummaryZh(
        kind: BirthCalendarKind,
        isLeapMonth: Bool
    ) -> String {
        switch kind {
        case .solar:
            return "曆法西曆"
        case .lunar:
            return isLeapMonth ? "曆法農曆，閏月" : "曆法農曆"
        }
    }

    /// Human-readable remap target for the confirm sheet.
    static func remapSummaryZh(
        kind: BirthCalendarKind,
        year: Int,
        month: Int,
        day: Int,
        isLeap: Bool
    ) -> String {
        switch kind {
        case .solar:
            return String(format: "西曆 %d年%d月%d日", year, month, day)
        case .lunar:
            let monthLabel = isLeap ? String(format: "閏%d月", month) : String(format: "%d月", month)
            return String(format: "農曆 %d年%@%d日", year, monthLabel, day)
        }
    }
}
