import Foundation

/// NS-137 — 「為何要出生地」 why-first framing (真太陽時, not tracking).
///
/// Shared by onboarding city step + Profile birth edit so the ask stays
/// technical: longitude correction near 時辰 boundaries. Search is primary;
/// GPS is optional convenience only.
enum OnboardingCityWhy {
    /// Onboarding city step index (Date=2 · Gender=3 · Time=4 · City=5).
    static let onboardingStepIndex = 5

    /// Title — 繁中 primary.
    static let titleZh = "為何要出生地"
    /// Title — English secondary.
    static let titleEn = "Why birth place"

    /// Why-first subtitle (繁中) — Spec / Notion AC exact framing.
    static let whyZh = "出生地幫助校正真太陽時，讓靠近時辰交界的排盤更穩"
    /// Why-first subtitle (EN).
    static let whyEn =
        "Birth place helps correct true solar time so charts near a 時辰 boundary stay steadier."

    /// Search field prompt (繁中).
    static let searchPromptZh = "搜尋城市（中／英）"
    static let searchPromptEn = "Search city (ZH / EN)"

    /// Optional GPS convenience CTA (secondary).
    static let gpsCTAZh = "用目前位置填入"
    static let gpsCTAEn = "Use current location"
    /// GPS helper explanation — convenience only.
    static let gpsHintZh = "僅方便帶入最近城市 · 可拒絕，不影響繼續"
    static let gpsHintEn = "Fills the nearest city for convenience — decline never blocks setup"

    /// Empty search results hint.
    static let emptyResultsZh = "找不到城市，試試「台北」或 Taipei"
    static let emptyResultsEn = "No match — try Taipei or 香港"

    /// Banned fear / surveillance / FOMO fragments (must never appear in UI copy).
    static let bannedFragments: [String] = [
        "不填就排錯命運",
        "排錯命運",
        "錯地毀一生",
        "必須開啟定位",
        "拒絕定位無法排盤",
        "不給位置算不準一生",
        "開啟定位才能算命",
        "追蹤你的位置",
        "大凶",
        "命運已定",
    ]

    static func title(language: AppPreferencesStore.Language = .zhHant) -> String {
        language == .en ? titleEn : titleZh
    }

    static func why(language: AppPreferencesStore.Language = .zhHant) -> String {
        language == .en ? whyEn : whyZh
    }

    static func isCopySafe(_ text: String) -> Bool {
        !bannedFragments.contains { text.contains($0) }
    }
}
