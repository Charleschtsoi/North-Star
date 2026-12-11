import Foundation

/// Finite post-reveal 「兩種視角」 beat — why 北辰 carries both 八字 and 紫微 (NS-136).
///
/// Sits after NS-24 dual-chart reveal (+ 日主·命宮 line) and before NS-92 Daily handoff.
/// One breath only: jobs of each lens, optional chart glance, skippable primary continue.
struct OnboardingDualLensContent: Equatable, Sendable {
    /// Soft identity crumb from reveal (日主·命宮), never birth PII.
    let identityZh: String
    /// Eyebrow (繁中).
    let eyebrowZh: String
    /// Eyebrow (EN).
    let eyebrowEn: String
    /// Title (繁中).
    let titleZh: String
    /// Title (EN).
    let titleEn: String
    /// 八字 job line (繁中).
    let baziJobZh: String
    /// 八字 job line (EN).
    let baziJobEn: String
    /// 紫微 job line (繁中).
    let ziweiJobZh: String
    /// 紫微 job line (EN).
    let ziweiJobEn: String
    /// Soft peek CTA — 八字 (繁中).
    let peekBaziZh: String
    let peekBaziEn: String
    /// Soft peek CTA — 紫微 (繁中).
    let peekZiweiZh: String
    let peekZiweiEn: String
    /// Primary continue → NS-92 climax / Daily handoff (繁中).
    let primaryCTAZh: String
    let primaryCTAEn: String

    static let eyebrowZhDefault = "兩種視角"
    static let eyebrowEnDefault = "Two lenses"
    static let titleZhDefault = "北辰為什麼帶雙盤"
    static let titleEnDefault = "Why 北辰 carries both charts"
    static let baziJobZhDefault = "八字 · 時間節奏"
    static let baziJobEnDefault = "八字 — the rhythm of time"
    static let ziweiJobZhDefault = "紫微 · 人生領域"
    static let ziweiJobEnDefault = "紫微 — the domains of a life"
    static let peekBaziZhDefault = "先看八字"
    static let peekBaziEnDefault = "Peek 八字"
    static let peekZiweiZhDefault = "先看紫微"
    static let peekZiweiEnDefault = "Peek 紫微"
    static let primaryCTAZhDefault = "看看今日指引"
    static let primaryCTAEnDefault = "See today's guidance"
}

/// Which optional chart glance the user opened from the dual-lens beat.
enum OnboardingDualLensPeek: String, Equatable, Sendable {
    case bazi
    case ziwei
}

/// Builds dual-lens copy from reveal identity (testable without SwiftUI).
enum OnboardingDualLensBuilder {
    /// Banned fear / marketplace fragments — education for agency, not homework guilt (NS-51).
    static let bannedFragments: [String] = [
        "大凶",
        "大吉大利",
        "大吉",
        "必做",
        "保證",
        "治病",
        "疾病",
        "死亡",
        "發財",
        "開運",
        "算命師",
        "加購",
        "升級解鎖",
        "必須學會",
        "才算完整",
        "朋友都在等你",
    ]

    /// Resolve beat content from the post-reveal identity line.
    static func make(identitySummary: String) -> OnboardingDualLensContent {
        let identity = identitySummary.trimmingCharacters(in: .whitespacesAndNewlines)
        let crumb = identity.isEmpty ? DualIdentitySummary.productSpecExample : identity
        let content = OnboardingDualLensContent(
            identityZh: crumb,
            eyebrowZh: OnboardingDualLensContent.eyebrowZhDefault,
            eyebrowEn: OnboardingDualLensContent.eyebrowEnDefault,
            titleZh: OnboardingDualLensContent.titleZhDefault,
            titleEn: OnboardingDualLensContent.titleEnDefault,
            baziJobZh: OnboardingDualLensContent.baziJobZhDefault,
            baziJobEn: OnboardingDualLensContent.baziJobEnDefault,
            ziweiJobZh: OnboardingDualLensContent.ziweiJobZhDefault,
            ziweiJobEn: OnboardingDualLensContent.ziweiJobEnDefault,
            peekBaziZh: OnboardingDualLensContent.peekBaziZhDefault,
            peekBaziEn: OnboardingDualLensContent.peekBaziEnDefault,
            peekZiweiZh: OnboardingDualLensContent.peekZiweiZhDefault,
            peekZiweiEn: OnboardingDualLensContent.peekZiweiEnDefault,
            primaryCTAZh: OnboardingDualLensContent.primaryCTAZhDefault,
            primaryCTAEn: OnboardingDualLensContent.primaryCTAEnDefault
        )
        for text in [
            content.titleZh, content.baziJobZh, content.ziweiJobZh,
            content.primaryCTAZh, content.peekBaziZh, content.peekZiweiZh,
        ] {
            assertCopyIsSafe(text)
        }
        return content
    }

    /// Soft assert for tests / debug — returns `false` when banned copy slips in.
    @discardableResult
    static func assertCopyIsSafe(_ text: String) -> Bool {
        for fragment in bannedFragments where text.contains(fragment) {
            assertionFailure("Onboarding dual-lens copy must not contain \(fragment)")
            return false
        }
        return true
    }

    /// Whether a dual-lens surface string is free of banned fear / upsell fragments.
    static func isCopySafe(_ text: String) -> Bool {
        !bannedFragments.contains { text.contains($0) }
    }

    /// Peek glance must stay a breath — not a full 十二宮 / 十神 dump.
    static func peekIsGlanceOnly(pillarCount: Int, palacePreviewCount: Int) -> Bool {
        pillarCount <= 4 && palacePreviewCount <= 1
    }
}
