import Foundation

/// Chart system for an in-lesson 「找找你的盤」 locate (NS-107).
enum ExploreLocateSystem: String, Equatable, Sendable, Codable {
    case bazi
    case ziwei
}

/// Optional locate-practice schema attached to an NS-68 Explore lesson (NS-107).
///
/// Shape: `{ system: bazi|ziwei, target_key, hint_zh, hint_en }` plus optional
/// dual glossary key when NS-69 catalog offers a parallel-system peek.
struct ExploreLocateStep: Equatable, Sendable, Codable {
    /// Which natal system the mini-chart focuses.
    let system: ExploreLocateSystem
    /// Stable target id (e.g. `ming_gong`, `day_master`, `sihua`).
    let targetKey: String
    /// Gentle nudge shown on a wrong tap (繁中).
    let hintZh: String
    /// Gentle nudge shown on a wrong tap (EN).
    let hintEn: String
    /// Optional NS-69 dual partner glossary key (at most one peek / lesson).
    let dualGlossaryKey: String?

    init(
        system: ExploreLocateSystem,
        targetKey: String,
        hintZh: String,
        hintEn: String,
        dualGlossaryKey: String? = nil
    ) {
        self.system = system
        self.targetKey = targetKey
        self.hintZh = hintZh
        self.hintEn = hintEn
        self.dualGlossaryKey = dualGlossaryKey
    }

    func hint(language: AppPreferencesStore.Language) -> String {
        language == .en ? hintEn : hintZh
    }

    /// Whether 「另一盤怎麼說」 may appear (dual mapping present).
    var offersDualPeek: Bool {
        guard let dualGlossaryKey, !dualGlossaryKey.isEmpty else { return false }
        return true
    }
}

/// One tappable candidate on the locate mini-chart (large hit target).
struct ExploreLocateCandidate: Equatable, Identifiable, Sendable {
    let id: String
    /// Display label (繁中 primary).
    let labelZh: String
    let labelEn: String
    /// True when this candidate is the single correct locate target.
    let isCorrect: Bool

    func label(language: AppPreferencesStore.Language) -> String {
        language == .en ? labelEn : labelZh
    }
}

/// Outcome of a locate attempt — never a grade or XP (NS-107).
enum ExploreLocateOutcome: Equatable, Sendable {
    case idle
    case wrongNudge
    case found
    case skipped
}

/// Localization keys for in-lesson locate chrome (NS-107).
enum ExploreLocateKeys {
    static let headline = "explore_locate.headline"
    static let supporting = "explore_locate.supporting"
    static let foundCTA = "explore_locate.found_cta"
    static let skipCTA = "explore_locate.skip_cta"
    static let dualPeekCTA = "explore_locate.dual_peek_cta"
    static let dualPeekTitle = "explore_locate.dual_peek_title"
    static let dualPeekClose = "explore_locate.dual_peek_close"
    static let successLine = "explore_locate.success_line"
    static let skippedLine = "explore_locate.skipped_line"

    static let all: [String] = [
        headline, supporting, foundCTA, skipCTA,
        dualPeekCTA, dualPeekTitle, dualPeekClose,
        successLine, skippedLine,
    ]
}

/// 繁中 primary / EN secondary chrome for 「找找你的盤」 (NS-107).
enum ExploreLocateL10n {
    private static let zhHant: [String: String] = [
        ExploreLocateKeys.headline: "找找你的盤",
        ExploreLocateKeys.supporting: "在你自己的盤上，輕輕認出今天這一層。",
        ExploreLocateKeys.foundCTA: "找到了",
        ExploreLocateKeys.skipCTA: "先略過",
        ExploreLocateKeys.dualPeekCTA: "另一盤怎麼說",
        ExploreLocateKeys.dualPeekTitle: "另一盤一瞥",
        ExploreLocateKeys.dualPeekClose: "收下了",
        ExploreLocateKeys.successLine: "認得了——就這一處就夠。",
        ExploreLocateKeys.skippedLine: "沒關係，之後回盤上再找也行。",
    ]

    private static let en: [String: String] = [
        ExploreLocateKeys.headline: "Find it on your chart",
        ExploreLocateKeys.supporting: "Gently spot today’s idea on your own chart.",
        ExploreLocateKeys.foundCTA: "Found it",
        ExploreLocateKeys.skipCTA: "Skip for now",
        ExploreLocateKeys.dualPeekCTA: "How the other chart says it",
        ExploreLocateKeys.dualPeekTitle: "A quick peek at the other chart",
        ExploreLocateKeys.dualPeekClose: "Got it",
        ExploreLocateKeys.successLine: "Recognized — one spot is enough.",
        ExploreLocateKeys.skippedLine: "All good — you can find it on the chart later.",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }
}

/// Builds locate candidates + dual peek content from chart facts (NS-107).
///
/// Prefer deterministic natal anchors (日主 / 命宮) — no casino quiz bank.
enum ExploreLocateBuilder {
    /// Soft session budget for the dual peek sheet (seconds).
    static let dualPeekBudgetSeconds = 60

    /// Fragments banned from locate chrome (shame / doom / XP / FOMO).
    static let bannedFragments: [String] = [
        "大凶",
        "倒霉",
        "別人找到了",
        "連續打卡",
        "錯過就",
        "答錯扣分",
        "XP",
        "leaderboard",
        "streak",
        "升級解鎖",
        "付費才能",
        "再答一次才准過",
    ]

    static func isCopySafe(_ text: String) -> Bool {
        !bannedFragments.contains { text.contains($0) }
    }

    /// Build large-hit-target candidates for the locate mini-chart.
    static func candidates(
        for step: ExploreLocateStep,
        facts: ExploreChartFacts
    ) -> [ExploreLocateCandidate] {
        switch step.system {
        case .bazi:
            return baziCandidates(targetKey: step.targetKey, facts: facts)
        case .ziwei:
            return ziweiCandidates(targetKey: step.targetKey, facts: facts)
        }
    }

    /// Resolve dual peek payload when `dualGlossaryKey` is set (NS-69 table).
    static func dualPeek(
        for step: ExploreLocateStep,
        facts: ExploreChartFacts
    ) -> ExploreLocateDualPeek? {
        guard let key = step.dualGlossaryKey, !key.isEmpty else { return nil }
        let term = ChartExploreCatalog.term(forKey: key)
        let titleZh = term?.titleZh ?? "另一盤"
        let titleEn = term?.titleEn ?? "Other chart"
        let bodyZh: String
        let bodyEn: String
        if key.hasPrefix("bazi.") {
            let dm = facts.dayMaster.isEmpty ? "日主" : facts.dayMaster
            bodyZh = "八字這一側，常用「\(dm)」當「我」的座標——同一主題，換時間節奏來說。"
            bodyEn = "On the BaZi side, 「\(dm)」 names “me” — same theme, told as time rhythm."
        } else {
            let ming = facts.mingGongStars.isEmpty ? "命宮" : facts.mingGongLabel
            bodyZh = "紫微這一側，常用命宮「\(ming)」當底色——同一主題，換人生房間來說。"
            bodyEn = "On the Zi Wei side, 命宮 「\(ming)」 is the base tone — same theme, told as life rooms."
        }
        return ExploreLocateDualPeek(
            glossaryKey: key,
            titleZh: titleZh,
            titleEn: titleEn,
            bodyZh: bodyZh,
            bodyEn: bodyEn,
            budgetSeconds: dualPeekBudgetSeconds
        )
    }

    /// Default locate steps for the fixed NS-68 path modules.
    static func locateStep(for moduleId: ExplorePathModuleId, facts: ExploreChartFacts) -> ExploreLocateStep {
        switch moduleId {
        case .twelvePalaces:
            return ExploreLocateStep(
                system: .ziwei,
                targetKey: "ming_gong",
                hintZh: "試試找「命宮」——你坐下的那一間。",
                hintEn: "Try 命宮 — the room you sit in.",
                dualGlossaryKey: nil
            )
        case .fourteenStars:
            // Dual peek only when natal 命宮 includes 七殺 (NS-69 dual mapping).
            let dual: String? = facts.mingGongStars.contains("七殺")
                ? "bazi.shishen"
                : nil
            return ExploreLocateStep(
                system: .ziwei,
                targetKey: "ming_gong_star",
                hintZh: "看看命宮那一顆主星音色——輕輕點一下就好。",
                hintEn: "Tap the major star coloring your 命宮 — one gentle tap.",
                dualGlossaryKey: dual
            )
        case .dayMasterWuxing:
            return ExploreLocateStep(
                system: .bazi,
                targetKey: "day_master",
                hintZh: "日柱那一干，就是「我」——日主在那裡。",
                hintEn: "The day stem is “me” — your Day Master lives there.",
                dualGlossaryKey: nil
            )
        case .sihuaIntro:
            return ExploreLocateStep(
                system: .ziwei,
                targetKey: "sihua",
                hintZh: "四化是飛動標註——先認出「化」這個字就好。",
                hintEn: "四化 are flying notes — spotting the 化 mark is enough.",
                dualGlossaryKey: nil
            )
        }
    }

    private static func baziCandidates(
        targetKey: String,
        facts: ExploreChartFacts
    ) -> [ExploreLocateCandidate] {
        let dayLabel = facts.dayMaster.isEmpty ? "日主" : facts.dayMaster
        return [
            ExploreLocateCandidate(
                id: "year_pillar",
                labelZh: "年柱",
                labelEn: "Year",
                isCorrect: false
            ),
            ExploreLocateCandidate(
                id: "month_pillar",
                labelZh: "月柱",
                labelEn: "Month",
                isCorrect: false
            ),
            ExploreLocateCandidate(
                id: "day_master",
                labelZh: "日柱 · \(dayLabel)",
                labelEn: "Day · \(dayLabel)",
                isCorrect: targetKey == "day_master" || targetKey == "日主"
            ),
            ExploreLocateCandidate(
                id: "hour_pillar",
                labelZh: "時柱",
                labelEn: "Hour",
                isCorrect: false
            ),
        ]
    }

    private static func ziweiCandidates(
        targetKey: String,
        facts: ExploreChartFacts
    ) -> [ExploreLocateCandidate] {
        let mingStar = facts.mingGongStars.first ?? "主星"
        let mingCorrect = targetKey == "ming_gong" || targetKey == "ming_gong_star"
        let sihuaCorrect = targetKey == "sihua"
        return [
            ExploreLocateCandidate(
                id: "ming_gong",
                labelZh: targetKey == "ming_gong_star" ? "命宮 · \(mingStar)" : "命宮",
                labelEn: targetKey == "ming_gong_star" ? "Life · \(mingStar)" : "Life palace",
                isCorrect: mingCorrect
            ),
            ExploreLocateCandidate(
                id: "wealth_palace",
                labelZh: "財帛宮",
                labelEn: "Wealth",
                isCorrect: false
            ),
            ExploreLocateCandidate(
                id: "career_palace",
                labelZh: "官祿宮",
                labelEn: "Career",
                isCorrect: false
            ),
            ExploreLocateCandidate(
                id: "sihua",
                labelZh: "四化標註",
                labelEn: "Sihua mark",
                isCorrect: sihuaCorrect
            ),
        ]
    }
}

/// Finite dual-system peek content (≤60s sheet — not a second lesson) (NS-107).
struct ExploreLocateDualPeek: Equatable, Sendable {
    let glossaryKey: String
    let titleZh: String
    let titleEn: String
    let bodyZh: String
    let bodyEn: String
    let budgetSeconds: Int

    func title(language: AppPreferencesStore.Language) -> String {
        language == .en ? titleEn : titleZh
    }

    func body(language: AppPreferencesStore.Language) -> String {
        language == .en ? bodyEn : bodyZh
    }
}

/// Session helpers for locate practice state (NS-107).
enum ExploreLocatePractice {
    /// Evaluate a tap — correct advances; wrong only nudges (never shame).
    static func outcome(
        tapping candidate: ExploreLocateCandidate,
        current: ExploreLocateOutcome
    ) -> ExploreLocateOutcome {
        if current == .found || current == .skipped { return current }
        return candidate.isCorrect ? .found : .wrongNudge
    }

    /// 「找到了」 confirm without requiring a precision tap.
    static func confirmFound(current: ExploreLocateOutcome) -> ExploreLocateOutcome {
        if current == .skipped { return .skipped }
        return .found
    }

    static func skip(current: ExploreLocateOutcome) -> ExploreLocateOutcome {
        if current == .found { return .found }
        return .skipped
    }
}
