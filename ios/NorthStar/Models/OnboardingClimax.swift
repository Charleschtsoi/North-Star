import Foundation

/// Post-reveal onboarding climax — identity + one agency line + Daily CTA (NS-92).
///
/// Keeps Spec §3.1 exit focused on today's guidance instead of friends / OS permission / paywall.
struct OnboardingClimaxContent: Equatable, Sendable {
    /// 日主·命宮 one-liner, e.g. 「壬水 · 紫微天府」.
    /// When birth-time precision is unknown, day-master-led only (NS-108).
    let identityZh: String
    /// Short agency sentence (繁體中文 primary).
    let agencySentenceZh: String
    /// English secondary agency sentence.
    let agencySentenceEn: String
    /// Primary CTA label (繁中).
    let primaryCTAZh: String
    /// Primary CTA label (EN).
    let primaryCTAEn: String
    /// Quieter secondary skip label (繁中).
    let secondaryCTAZh: String
    /// Quieter secondary skip label (EN).
    let secondaryCTAEn: String
    /// NS-108 honesty chip when precision is unknown (`nil` otherwise).
    let honestyChipZh: String?
    /// English secondary honesty chip.
    let honestyChipEn: String?
    /// Soft 「稍後用定盤確認」 CTA (Profile / NS-23); `nil` when not unknown.
    let softRefineCTAZh: String?
    let softRefineCTAEn: String?

    /// Deep-link / analytics source when landing on 每日.
    static let dailySource = "onboarding_wow"

    static let primaryCTAZhDefault = "看今日指引"
    static let primaryCTAEnDefault = "See today's guidance"
    static let secondaryCTAZhDefault = "稍後再說"
    static let secondaryCTAEnDefault = "Maybe later"

    var showsHonesty: Bool { honestyChipZh != nil }
}

/// Builds climax copy from dual-chart / offline identity (testable without SwiftUI).
enum OnboardingClimaxBuilder {
    /// Banned fear / marketplace fragments — climax must stay agency/wellness (NS-51 / NS-92).
    static let bannedFragments: [String] = [
        "大凶",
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
        "朋友都在等你",
    ]

    /// Resolve climax content from reveal identity summary.
    ///
    /// - Parameter precision: When ``unknown``, suppress confident 命宮主星 claims
    ///   and attach the NS-108 honesty chip + soft 定盤 refine CTA.
    static func make(
        identitySummary: String,
        dayMaster: String = "",
        precision: BirthTimePrecisionKind = .shichen,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> OnboardingClimaxContent {
        let rawIdentity = identitySummary.trimmingCharacters(in: .whitespacesAndNewlines)
        let unknown = BirthTimeHonestyPolicy.requiresHonesty(precision)
        let identity: String
        if unknown {
            identity = BirthTimeHonestyCopy.climaxIdentityZh(dayMaster: dayMaster)
        } else {
            identity = rawIdentity.isEmpty ? DualIdentitySummary.productSpecExample : rawIdentity
        }
        let line = agencyLine(dayMaster: dayMaster, identity: identity, now: now, calendar: calendar)
        assertCopyIsSafe(line.zh)
        assertCopyIsSafe(line.en)
        if unknown {
            assertCopyIsSafe(BirthTimeHonestyCopy.chipZh)
            assertCopyIsSafe(BirthTimeHonestyCopy.softRefineCTAZh)
        }
        return OnboardingClimaxContent(
            identityZh: identity,
            agencySentenceZh: line.zh,
            agencySentenceEn: line.en,
            primaryCTAZh: OnboardingClimaxContent.primaryCTAZhDefault,
            primaryCTAEn: OnboardingClimaxContent.primaryCTAEnDefault,
            secondaryCTAZh: OnboardingClimaxContent.secondaryCTAZhDefault,
            secondaryCTAEn: OnboardingClimaxContent.secondaryCTAEnDefault,
            honestyChipZh: unknown ? BirthTimeHonestyCopy.chipZh : nil,
            honestyChipEn: unknown ? BirthTimeHonestyCopy.chipEn : nil,
            softRefineCTAZh: unknown ? BirthTimeHonestyCopy.softRefineCTAZh : nil,
            softRefineCTAEn: unknown ? BirthTimeHonestyCopy.softRefineCTAEn : nil
        )
    }

    /// Agency sentence bank — recognition + usefulness, never destiny terror.
    static func agencyLine(
        dayMaster: String,
        identity: String,
        now: Date,
        calendar: Calendar
    ) -> (zh: String, en: String) {
        let element = wuXingHint(from: dayMaster.isEmpty ? identity : dayMaster)
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: now) ?? 1
        let bank = agencyBank(for: element)
        let pick = bank[dayOfYear % bank.count]
        assertCopyIsSafe(pick.zh)
        assertCopyIsSafe(pick.en)
        return pick
    }

    /// Map 日主 / identity crumb to a 五行 hint for tone variation.
    static func wuXingHint(from dayMasterOrIdentity: String) -> String {
        let raw = dayMasterOrIdentity
        for el in ["木", "火", "土", "金", "水"] {
            if raw.contains(el) { return el }
        }
        return "平"
    }

    private static func agencyBank(for element: String) -> [(zh: String, en: String)] {
        switch element {
        case "木":
            return [
                ("你已在盤裡認出自己。今天先用一句指引，走一小步就好。",
                 "You've found yourself in the chart. Let today's line guide one small step."),
                ("根在，就不急著長滿整座山。看今日一句，再決定怎麼伸展。",
                 "Roots hold — no rush to cover the mountain. Read today's line, then choose how to grow."),
            ]
        case "火":
            return [
                ("亮處不必一次點完。先看今日指引，選一個溫的方向。",
                 "You don't need every light at once. See today's guidance, then pick one warm direction."),
                ("熱意已有；今日一句幫你把火收成可用的暖。",
                 "The spark is here — today's line turns heat into usable warmth."),
            ]
        case "土":
            return [
                ("盤已立穩。今日指引像一塊可踩的石，不必一次走完全程。",
                 "The chart stands firm. Today's guidance is one stone underfoot — not the whole road."),
                ("先站穩今日這一步；其餘的，留給之後慢慢堆。",
                 "Stand on today's step first; the rest can wait and stack later."),
            ]
        case "金":
            return [
                ("鋒芒不必外放。看今日指引，把力氣收成清晰的選擇。",
                 "No need to flash every edge. See today's guidance and shape one clear choice."),
                ("你已認得自己的輪廓。今日一句，幫你把力氣放在對的地方。",
                 "You've recognized your outline. Today's line puts strength where it belongs."),
            ]
        case "水":
            return [
                ("水知流向。看今日指引，順著可走的節奏前進就好。",
                 "Water knows its path. See today's guidance and move with a workable rhythm."),
                ("不必一次填滿整片海。今日一句，夠你先安住當下。",
                 "You needn't fill the whole sea at once. Today's line is enough to settle into now."),
            ]
        default:
            return [
                ("你已在雙盤裡認出自己。下一步很簡單：看今日指引。",
                 "You've recognized yourself in both charts. Next is simple: see today's guidance."),
                ("認識是起點；今日一句讓它變成可用的節奏。",
                 "Recognition is the start — today's line turns it into a usable rhythm."),
            ]
        }
    }

    /// Soft assert for tests / debug — returns `false` when banned copy slips in.
    @discardableResult
    static func assertCopyIsSafe(_ text: String) -> Bool {
        for fragment in bannedFragments where text.contains(fragment) {
            assertionFailure("Onboarding climax copy must not contain \(fragment)")
            return false
        }
        return true
    }

    /// Whether a climax surface string is free of banned fear / upsell fragments.
    static func isCopySafe(_ text: String) -> Bool {
        !bannedFragments.contains { text.contains($0) }
    }
}
