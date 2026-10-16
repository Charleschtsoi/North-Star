import Foundation

/// Which 命盤 system a glossary term belongs to (NS-69 dual nudge).
enum ChartExploreSystemScope: String, Equatable, Sendable {
    case bazi
    case ziwei
    /// Present in both systems — offer 「八字怎麼說 / 紫微怎麼說」 once.
    case both
}

/// Highlight target restored when returning from Explore → 命盤 (NS-69).
struct ChartHighlightTarget: Equatable, Sendable {
    enum Kind: String, Equatable, Sendable {
        case palace
        case star
        case pillar
        case shishen
        case sihua
        case dayMaster
        case generic
    }

    let kind: Kind
    /// Stable id: palace name, star name, pillar title (年/月/日/時), etc.
    let id: String

    static func palace(_ name: String) -> ChartHighlightTarget {
        ChartHighlightTarget(kind: .palace, id: name)
    }

    static func star(_ name: String) -> ChartHighlightTarget {
        ChartHighlightTarget(kind: .star, id: name)
    }

    static func pillar(_ title: String) -> ChartHighlightTarget {
        ChartHighlightTarget(kind: .pillar, id: title)
    }

    static func dayMaster(_ label: String = "日主") -> ChartHighlightTarget {
        ChartHighlightTarget(kind: .dayMaster, id: label)
    }

    static func sihua(_ kindZh: String) -> ChartHighlightTarget {
        ChartHighlightTarget(kind: .sihua, id: kindZh)
    }

    static func shishen(_ name: String) -> ChartHighlightTarget {
        ChartHighlightTarget(kind: .shishen, id: name)
    }

    static func generic(_ id: String) -> ChartHighlightTarget {
        ChartHighlightTarget(kind: .generic, id: id)
    }
}

/// One stable `glossary_key` routing row for chart ↔ Explore handoff (NS-69).
struct ChartExploreTerm: Identifiable, Equatable, Sendable {
    /// Stable CMS / local key (e.g. `ziwei.star.紫微`).
    let glossaryKey: String
    let titleZh: String
    let titleEn: String
    let scope: ChartExploreSystemScope
    /// Chart system to restore on 「回到我的盤」.
    let chartSystem: ChartSystem
    let highlight: ChartHighlightTarget
    /// Optional NS-68 path module when the term maps to a progressive lesson.
    let exploreModuleId: String?
    /// Paired key when `scope == .both` (other system's glossary entry).
    let dualGlossaryKey: String?

    var id: String { glossaryKey }

    var offersDualNudge: Bool {
        scope == .both && dualGlossaryKey != nil
    }
}

/// V1 routing table — top ~20 keys (日主, 命宮, 主星, 四化, 十神) (NS-69).
enum ChartExploreCatalog {
    /// Calm stub when CMS entry is missing — never error spam.
    static let missingStubZh = "這則說明尚在整理。先回你的盤，稍後再來。"
    static let missingStubEn = "This note is still being prepared. Return to your chart for now."

    static let learnCTAZh = "了解這個概念"
    static let learnCTAEn = "Learn this idea"
    static let returnCTAZh = "回到我的盤"
    static let returnCTAEn = "Back to my chart"
    static let dualBaziZh = "八字怎麼說"
    static let dualZiweiZh = "紫微怎麼說"

    /// Fixed v1 catalog (no network). Order is documentation-only.
    static let terms: [ChartExploreTerm] = [
        // 日主 / 五行
        ChartExploreTerm(
            glossaryKey: "bazi.day_master",
            titleZh: "日主",
            titleEn: "Day Master",
            scope: .bazi,
            chartSystem: .bazi,
            highlight: .dayMaster(),
            exploreModuleId: "day_master_wuxing",
            dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "bazi.wuxing",
            titleZh: "五行",
            titleEn: "Five Elements",
            scope: .bazi,
            chartSystem: .bazi,
            highlight: .dayMaster("五行"),
            exploreModuleId: "day_master_wuxing",
            dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "bazi.ganzhi",
            titleZh: "干支",
            titleEn: "Stem & Branch",
            scope: .bazi,
            chartSystem: .bazi,
            highlight: .pillar("日"),
            exploreModuleId: nil,
            dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "bazi.shishen",
            titleZh: "十神",
            titleEn: "Ten Gods",
            scope: .bazi,
            chartSystem: .bazi,
            highlight: .shishen("十神"),
            exploreModuleId: nil,
            dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "bazi.shensha",
            titleZh: "神煞",
            titleEn: "Shen Sha",
            scope: .bazi,
            chartSystem: .bazi,
            highlight: .generic("神煞"),
            exploreModuleId: nil,
            dualGlossaryKey: nil
        ),
        // 紫微 structures
        ChartExploreTerm(
            glossaryKey: "ziwei.twelve_palaces",
            titleZh: "十二宮",
            titleEn: "Twelve Palaces",
            scope: .ziwei,
            chartSystem: .ziwei,
            highlight: .palace("命宮"),
            exploreModuleId: "palace_roles",
            dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.fourteen_stars",
            titleZh: "十四主星",
            titleEn: "Fourteen Major Stars",
            scope: .ziwei,
            chartSystem: .ziwei,
            highlight: .star("紫微"),
            exploreModuleId: "major_stars",
            dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.sihua",
            titleZh: "四化",
            titleEn: "Sihua",
            scope: .ziwei,
            chartSystem: .ziwei,
            highlight: .sihua("化祿"),
            exploreModuleId: "sihua_intro",
            dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.palace.命宮",
            titleZh: "命宮",
            titleEn: "Life Palace",
            scope: .ziwei,
            chartSystem: .ziwei,
            highlight: .palace("命宮"),
            exploreModuleId: "palace_roles",
            dualGlossaryKey: nil
        ),
        // 14 majors (七殺 is dual with 八字十神)
        ChartExploreTerm(
            glossaryKey: "ziwei.star.紫微", titleZh: "紫微", titleEn: "Zi Wei",
            scope: .ziwei, chartSystem: .ziwei, highlight: .star("紫微"),
            exploreModuleId: "major_stars", dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.star.天機", titleZh: "天機", titleEn: "Tian Ji",
            scope: .ziwei, chartSystem: .ziwei, highlight: .star("天機"),
            exploreModuleId: "major_stars", dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.star.太陽", titleZh: "太陽", titleEn: "Tai Yang",
            scope: .ziwei, chartSystem: .ziwei, highlight: .star("太陽"),
            exploreModuleId: "major_stars", dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.star.武曲", titleZh: "武曲", titleEn: "Wu Qu",
            scope: .ziwei, chartSystem: .ziwei, highlight: .star("武曲"),
            exploreModuleId: "major_stars", dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.star.天同", titleZh: "天同", titleEn: "Tian Tong",
            scope: .ziwei, chartSystem: .ziwei, highlight: .star("天同"),
            exploreModuleId: "major_stars", dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.star.廉貞", titleZh: "廉貞", titleEn: "Lian Zhen",
            scope: .ziwei, chartSystem: .ziwei, highlight: .star("廉貞"),
            exploreModuleId: "major_stars", dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.star.天府", titleZh: "天府", titleEn: "Tian Fu",
            scope: .ziwei, chartSystem: .ziwei, highlight: .star("天府"),
            exploreModuleId: "major_stars", dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.star.太陰", titleZh: "太陰", titleEn: "Tai Yin",
            scope: .ziwei, chartSystem: .ziwei, highlight: .star("太陰"),
            exploreModuleId: "major_stars", dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.star.貪狼", titleZh: "貪狼", titleEn: "Tan Lang",
            scope: .ziwei, chartSystem: .ziwei, highlight: .star("貪狼"),
            exploreModuleId: "major_stars", dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.star.巨門", titleZh: "巨門", titleEn: "Ju Men",
            scope: .ziwei, chartSystem: .ziwei, highlight: .star("巨門"),
            exploreModuleId: "major_stars", dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.star.天相", titleZh: "天相", titleEn: "Tian Xiang",
            scope: .ziwei, chartSystem: .ziwei, highlight: .star("天相"),
            exploreModuleId: "major_stars", dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.star.天梁", titleZh: "天梁", titleEn: "Tian Liang",
            scope: .ziwei, chartSystem: .ziwei, highlight: .star("天梁"),
            exploreModuleId: "major_stars", dualGlossaryKey: nil
        ),
        // Dual: 七殺 appears in 八字十神 and 紫微主星
        ChartExploreTerm(
            glossaryKey: "ziwei.star.七殺",
            titleZh: "七殺",
            titleEn: "Qi Sha",
            scope: .both,
            chartSystem: .ziwei,
            highlight: .star("七殺"),
            exploreModuleId: "major_stars",
            dualGlossaryKey: "bazi.shishen"
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.star.破軍",
            titleZh: "破軍",
            titleEn: "Po Jun",
            scope: .ziwei,
            chartSystem: .ziwei,
            highlight: .star("破軍"),
            exploreModuleId: "major_stars",
            dualGlossaryKey: nil
        ),
        // 四化 kinds
        ChartExploreTerm(
            glossaryKey: "ziwei.sihua.化祿",
            titleZh: "化祿",
            titleEn: "Hua Lu",
            scope: .ziwei,
            chartSystem: .ziwei,
            highlight: .sihua("化祿"),
            exploreModuleId: "sihua_intro",
            dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.sihua.化權",
            titleZh: "化權",
            titleEn: "Hua Quan",
            scope: .ziwei,
            chartSystem: .ziwei,
            highlight: .sihua("化權"),
            exploreModuleId: "sihua_intro",
            dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.sihua.化科",
            titleZh: "化科",
            titleEn: "Hua Ke",
            scope: .ziwei,
            chartSystem: .ziwei,
            highlight: .sihua("化科"),
            exploreModuleId: "sihua_intro",
            dualGlossaryKey: nil
        ),
        ChartExploreTerm(
            glossaryKey: "ziwei.sihua.化忌",
            titleZh: "化忌",
            titleEn: "Hua Ji",
            scope: .ziwei,
            chartSystem: .ziwei,
            highlight: .sihua("化忌"),
            exploreModuleId: "sihua_intro",
            dualGlossaryKey: nil
        ),
    ]

    private static var byKey: [String: ChartExploreTerm] {
        Dictionary(uniqueKeysWithValues: terms.map { ($0.glossaryKey, $0) })
    }

    static func term(forKey key: String) -> ChartExploreTerm? {
        byKey[key]
    }

    /// Resolve display term (+ optional system hint) to a catalog row or inferred key.
    static func resolve(
        displayTerm: String,
        systemHint: String? = nil,
        glossaryKey hintKey: String? = nil
    ) -> ChartExploreTerm? {
        if let hintKey, let hit = term(forKey: hintKey) {
            return hit
        }
        let t = displayTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return nil }

        if let exact = terms.first(where: { $0.titleZh == t }) {
            // Prefer system-matching row when dual titles collide (七殺).
            if let systemHint, exact.scope == .both || terms.filter({ $0.titleZh == t }).count > 1 {
                let preferred = terms.first {
                    $0.titleZh == t && (
                        (systemHint == "bazi" && ($0.scope == .bazi || $0.glossaryKey.hasPrefix("bazi.")))
                            || (systemHint == "ziwei" && ($0.scope == .ziwei || $0.scope == .both || $0.glossaryKey.hasPrefix("ziwei.")))
                    )
                }
                return preferred ?? exact
            }
            return exact
        }

        // Infer from local NS-47 aliases when not in catalog.
        if let local = localKey(for: t, system: systemHint) {
            if let hit = term(forKey: local) { return hit }
            let system: ChartSystem = (systemHint == "bazi" || local.hasPrefix("bazi.")) ? .bazi : .ziwei
            let scope: ChartExploreSystemScope = local.hasPrefix("bazi.") ? .bazi : .ziwei
            let highlight: ChartHighlightTarget
            if local.hasPrefix("ziwei.palace.") {
                highlight = .palace(t == "事業" ? "官祿" : t)
            } else if local.hasPrefix("ziwei.star.") {
                highlight = .star(t)
            } else if local == "bazi.shishen" {
                highlight = .shishen(t)
            } else {
                highlight = system == .bazi ? .dayMaster(t) : .generic(t)
            }
            return ChartExploreTerm(
                glossaryKey: local,
                titleZh: t,
                titleEn: t,
                scope: scope,
                chartSystem: system,
                highlight: highlight,
                exploreModuleId: nil,
                dualGlossaryKey: nil
            )
        }
        return nil
    }

    /// Local glossary_key aliases (mirrors NS-47 offline resolve).
    static func localKey(for term: String, system: String?) -> String? {
        let t = term.trimmingCharacters(in: .whitespacesAndNewlines)
        let stars: Set<String> = [
            "紫微", "天機", "太陽", "武曲", "天同", "廉貞",
            "天府", "太陰", "貪狼", "巨門", "天相", "天梁", "七殺", "破軍",
        ]
        let palaces: Set<String> = [
            "命宮", "兄弟", "夫妻", "子女", "財帛", "疾厄",
            "遷移", "交友", "官祿", "事業", "田宅", "福德", "父母",
        ]
        if stars.contains(t) { return "ziwei.star.\(t)" }
        if t == "事業" { return "ziwei.palace.官祿" }
        if palaces.contains(t) { return "ziwei.palace.\(t)" }
        if system == "bazi" {
            let shishen: Set<String> = [
                "比肩", "劫財", "食神", "傷官", "偏財", "正財",
                "七殺", "正官", "偏印", "正印",
            ]
            if shishen.contains(t) { return "bazi.shishen" }
            if t == "日主" { return "bazi.day_master" }
            return "bazi.shensha"
        }
        return nil
    }

    /// Dual partner term when the catalog marks `scope == .both`.
    static func dualPartner(of term: ChartExploreTerm) -> ChartExploreTerm? {
        guard let key = term.dualGlossaryKey else { return nil }
        return self.term(forKey: key)
    }
}

/// Copy helpers for handoff chrome (繁中 primary).
enum ChartExploreHandoffL10n {
    static func learnCTA(language: AppPreferencesStore.Language) -> String {
        language == .en ? ChartExploreCatalog.learnCTAEn : ChartExploreCatalog.learnCTAZh
    }

    static func returnCTA(language: AppPreferencesStore.Language) -> String {
        language == .en ? ChartExploreCatalog.returnCTAEn : ChartExploreCatalog.returnCTAZh
    }

    static func missingStub(language: AppPreferencesStore.Language) -> String {
        language == .en ? ChartExploreCatalog.missingStubEn : ChartExploreCatalog.missingStubZh
    }
}

/// Session bookmark so Explore can restore chart mode + highlight (NS-69).
struct ChartExploreReturnContext: Equatable, Sendable {
    let glossaryKey: String
    let chartSystem: ChartSystem
    let highlight: ChartHighlightTarget
}

/// Pending Explore learn destination opened from a chart sheet (NS-69).
struct ChartExploreLearnRequest: Equatable, Sendable {
    let glossaryKey: String
    let titleHint: String
    let returnContext: ChartExploreReturnContext
    /// Whether dual toggle may appear (caller still gates "once").
    let offersDualNudge: Bool
}

/// Dual-explain side the user is reading (NS-69).
enum DualExplainSide: String, Equatable, Sendable {
    case bazi
    case ziwei

    var labelZh: String {
        switch self {
        case .bazi: return ChartExploreCatalog.dualBaziZh
        case .ziwei: return ChartExploreCatalog.dualZiweiZh
        }
    }

    var chartSystem: ChartSystem {
        switch self {
        case .bazi: return .bazi
        case .ziwei: return .ziwei
        }
    }
}
