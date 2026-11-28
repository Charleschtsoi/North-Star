import Foundation

/// NS-123 — 「排盤用性別」 why-first framing (chart math, not identity policing).
///
/// Shared by onboarding + Profile birth edit so the ask stays technical:
/// 紫微大運起運 direction needs traditional 陰陽 pairing. Engine values stay
/// ``female`` / ``male`` only for MVP.
enum OnboardingGenderWhy {
    /// Onboarding step index after birth date (Splash=0 · Welcome=1 · Date=2 · Gender=3).
    static let onboardingStepIndex = 3
    /// Birth-date step index (must precede gender).
    static let birthDateStepIndex = 2

    /// Title — 繁中 primary.
    static let titleZh = "排盤用性別"
    /// Title — English secondary.
    static let titleEn = "Chart gender"

    /// Why-first subtitle before the control (繁中).
    static let whyZh =
        "紫微大運起運依傳統陰陽配對約定方向——擇一即可，只用於排盤計算。"
    /// Why-first subtitle (EN).
    static let whyEn =
        "Zi Wei decade cycles use traditional yin/yang direction — pick one for chart math only."

    /// Kind validation hint (no shame).
    static let validationHintZh = "請先擇一，才能排出大運方向。"
    static let validationHintEn = "Please choose one so decade direction can be calculated."

    /// Female / male choice labels (繁中).
    static let femaleLabelZh = "女"
    static let maleLabelZh = "男"
    static let femaleLabelEn = "Female"
    static let maleLabelEn = "Male"

    /// Engine raw values — MVP 大運 accepts only these two.
    static let engineValues: Set<String> = ["female", "male"]

    /// Banned stereotype / fear / policing fragments (must never appear in UI copy).
    static let bannedFragments: [String] = [
        "女人運勢差",
        "男人比較旺",
        "選錯性別會毀",
        "性別決定命運",
        "必須誠實否則算錯",
        "身份審查",
        "大凶",
        "錯性別毀一生",
        "你應該是",
    ]

    static func title(language: AppPreferencesStore.Language = .zhHant) -> String {
        language == .en ? titleEn : titleZh
    }

    static func why(language: AppPreferencesStore.Language = .zhHant) -> String {
        language == .en ? whyEn : whyZh
    }

    static func validationHint(language: AppPreferencesStore.Language = .zhHant) -> String {
        language == .en ? validationHintEn : validationHintZh
    }

    static func isCopySafe(_ text: String) -> Bool {
        !bannedFragments.contains { text.contains($0) }
    }

    /// Whether `value` is an allowed engine gender for 大運.
    static func isEngineGender(_ value: String) -> Bool {
        engineValues.contains(value)
    }
}
