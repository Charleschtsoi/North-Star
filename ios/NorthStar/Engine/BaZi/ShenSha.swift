import Foundation

/// Allowlisted 神煞 kinds for consumer UI (NS-12a / 神煞恐懼清單 policy).
enum ShenShaKind: String, CaseIterable, Equatable, Sendable, Codable {
    case tianYi = "天乙貴人"
    case wenChang = "文昌"
    case tianDe = "天德"
    case yueDe = "月德"
    case lu = "祿神"
    case yiMa = "驛馬"
    case huaGai = "華蓋"
    case taoHua = "桃花"
    case yangRen = "羊刃"
    case kongWang = "空亡"
    case jiangXing = "將星"
    case hongLuan = "紅鸞"
    case tianXi = "天喜"
    case kuiGang = "魁罡"

    /// Display priority when capping chips on 命盤.
    var sortRank: Int {
        switch self {
        case .tianYi: return 0
        case .wenChang: return 1
        case .lu: return 2
        case .yiMa: return 3
        case .huaGai: return 4
        case .taoHua: return 5
        case .yangRen: return 6
        case .kuiGang: return 7
        case .tianDe, .yueDe: return 8
        case .jiangXing: return 9
        case .hongLuan, .tianXi: return 10
        case .kongWang: return 11
        }
    }
}

/// Hard denylist — never surface in consumer UI (fear / death / injury folklore).
enum ShenShaDenylist {
    static let names: Set<String> = [
        "喪門", "弔客", "吊客", "披麻",
        "血刃", "飛刃", "流霞",
        "天羅地網", "天羅", "地網",
        "孤鸞", "孤鸞煞", "陰差陽錯", "童子煞",
        "十惡大敗", "九醜", "四廢",
        "災煞", "白虎", "白虎煞",
        "劫煞", "亡神",
        "孤辰", "寡宿", // Tier A fear names — deferred until carefully rewritten lesson
    ]

    static func isDenied(_ name: String) -> Bool {
        names.contains(name)
    }

    /// Filter any upstream list before render.
    static func filterConsumerVisible(_ names: [String]) -> [String] {
        names.filter { !isDenied($0) }
    }
}

struct ShenShaHit: Equatable, Identifiable, Sendable {
    var id: String { "\(kind.rawValue)-\(pillars.joined(separator: "-"))-\(anchor)" }
    let kind: ShenShaKind
    /// Which pillars carry the mark (年/月/日/時).
    let pillars: [String]
    /// Branch or stem that triggered the match.
    let anchor: String
}

struct ShenShaGlossaryEntry: Equatable, Sendable {
    let kind: ShenShaKind
    let tendency: String
    let practice: String
}

enum ShenShaGlossary {
    static func entry(for kind: ShenShaKind) -> ShenShaGlossaryEntry {
        switch kind {
        case .tianYi:
            return .init(
                kind: kind,
                tendency: "關鍵時刻較容易遇到願意伸手的人——體面、能辦事的緣分偏多。",
                practice: "把貴人緣當放大器，不是依賴；自己的節奏與專業仍是根本。"
            )
        case .wenChang:
            return .init(
                kind: kind,
                tendency: "學習、文書與表達的氣質較明顯，吸收新知往往比較快。",
                practice: "把聰明用在可交付的寫作、考試或企劃上，比空轉念頭更養你。"
            )
        case .tianDe, .yueDe:
            return .init(
                kind: kind,
                tendency: "行事多一層緩衝感——古說「二德」主厚道與逢凶化小。",
                practice: "厚道不是忍氣；用清楚界線保護善意，善意才可持續。"
            )
        case .lu:
            return .init(
                kind: kind,
                tendency: "祿主衣食——較能靠本事換穩定生活，不易長期斷炊的意象。",
                practice: "把一技練深，比追逐運氣口號更貼近祿的意思。"
            )
        case .yiMa:
            return .init(
                kind: kind,
                tendency: "變動、外出、換環境的動能較強——動中求機會，也可能動中忙碌。",
                practice: "主動規劃「為什麼動」，避免窮忙；動之前先定一個收穫定義。"
            )
        case .huaGai:
            return .init(
                kind: kind,
                tendency: "精神世界豐、喜沉浸——與藝術、研究、獨處特別投緣。",
                practice: "享受獨處不是注定孤單；深度關係求精不求多。"
            )
        case .taoHua:
            return .init(
                kind: kind,
                tendency: "人緣與魅力能量較顯——容易被注意到，社交與審美感往往不差。",
                practice: "魅力是資源，不是道德分數；用清楚溝通照顧自己與對方的界線。"
            )
        case .yangRen:
            return .init(
                kind: kind,
                tendency: "行動力過剩、敢拚敢扛——能量本身無罪，看你導去哪裡。",
                practice: "練情緒節奏與收官；把鋒芒用在專業與責任，而不是硬衝。"
            )
        case .kongWang:
            return .init(
                kind: kind,
                tendency: "某些宮位能量偏淡——宜放下、重定義，而不是硬撐「一定要滿」。",
                practice: "空不一定是失敗；問自己：這裡該完成，還是該鬆手？"
            )
        case .jiangXing:
            return .init(
                kind: kind,
                tendency: "凝聚與統領的氣場——場面裡較能穩住節奏。",
                practice: "領導是服務結構，不是壓人；把魄力配上聆聽。"
            )
        case .hongLuan, .tianXi:
            return .init(
                kind: kind,
                tendency: "喜慶、互動升溫的象——感情與社交場合較有「好事將近」的氛圍感。",
                practice: "當氣氛提示，不要當成婚期判決；關係仍靠選擇與溝通。"
            )
        case .kuiGang:
            return .init(
                kind: kind,
                tendency: "果決、是非分明、執行力強——將才氣場，不是「命硬必克」。",
                practice: "剛直的功課是柔軟與妥協；舊書克偶之說不必照單全收。"
            )
        }
    }

    static let policyDisclaimer = """
    神煞是輔助標籤，用來提示傾向與節奏，不能取代日主、十神與五行整體。\
    不是醫療、法律或婚戀命運判決。\(Brand.appName) 不展示喪門、血刃等恐懼式災煞清單。
    """

    static let educationLine = "先看日主與十神骨架；神煞只是細節標籤——名字嚇人，不等於命運判決。"
}

/// Offline allowlist 神煞 annotator (NS-12a).
enum ShenShaEngine {
    /// Max chips on 命盤 — sparse, not a dump.
    static let consumerCap = 6

    static func annotate(natal: NatalBaZi) -> [ShenShaHit] {
        let pillars = parsedPillars(natal)
        var hits: [ShenShaHit] = []

        hits += matchTianYi(dayStem: natal.dayMasterStem, pillars: pillars)
        hits += matchWenChang(dayStem: natal.dayMasterStem, pillars: pillars)
        hits += matchTianDe(monthBranch: natal.monthBranch, pillars: pillars)
        hits += matchYueDe(monthBranch: natal.monthBranch, pillars: pillars)
        hits += matchLu(dayStem: natal.dayMasterStem, pillars: pillars)
        hits += matchSanHeStar(
            kind: .yiMa,
            map: ["申": "寅", "子": "寅", "辰": "寅", "寅": "申", "午": "申", "戌": "申",
                  "巳": "亥", "酉": "亥", "丑": "亥", "亥": "巳", "卯": "巳", "未": "巳"],
            referenceBranches: [natal.yearBranch, natal.dayBranch],
            pillars: pillars
        )
        hits += matchSanHeStar(
            kind: .huaGai,
            map: ["寅": "戌", "午": "戌", "戌": "戌", "亥": "未", "卯": "未", "未": "未",
                  "申": "辰", "子": "辰", "辰": "辰", "巳": "丑", "酉": "丑", "丑": "丑"],
            referenceBranches: [natal.yearBranch, natal.dayBranch],
            pillars: pillars
        )
        hits += matchSanHeStar(
            kind: .taoHua,
            map: ["申": "酉", "子": "酉", "辰": "酉", "寅": "卯", "午": "卯", "戌": "卯",
                  "巳": "午", "酉": "午", "丑": "午", "亥": "子", "卯": "子", "未": "子"],
            referenceBranches: [natal.yearBranch, natal.dayBranch],
            pillars: pillars
        )
        hits += matchSanHeStar(
            kind: .jiangXing,
            map: ["寅": "午", "午": "午", "戌": "午", "巳": "酉", "酉": "酉", "丑": "酉",
                  "申": "子", "子": "子", "辰": "子", "亥": "卯", "卯": "卯", "未": "卯"],
            referenceBranches: [natal.yearBranch, natal.dayBranch],
            pillars: pillars
        )
        hits += matchYangRen(dayStem: natal.dayMasterStem, pillars: pillars)
        hits += matchKongWang(dayLabel: natal.dayLabel, pillars: pillars)
        hits += matchHongLuanTianXi(yearBranch: natal.yearBranch, pillars: pillars)
        hits += matchKuiGang(dayLabel: natal.dayLabel)

        return consumerVisible(hits)
    }

    static func consumerVisible(_ hits: [ShenShaHit]) -> [ShenShaHit] {
        let filtered = hits.filter { !ShenShaDenylist.isDenied($0.kind.rawValue) }
        let deduped = Dictionary(grouping: filtered, by: \.kind)
            .values
            .compactMap { group -> ShenShaHit? in
                guard let first = group.first else { return nil }
                let pillars = Array(Set(group.flatMap(\.pillars))).sorted(by: pillarOrder)
                return ShenShaHit(kind: first.kind, pillars: pillars, anchor: first.anchor)
            }
        return deduped
            .sorted { $0.kind.sortRank < $1.kind.sortRank }
            .prefix(consumerCap)
            .map { $0 }
    }

    // MARK: - Parsers

    private struct PillarSlice: Equatable {
        let name: String
        let stem: String
        let branch: String
        let label: String
    }

    private static func parsedPillars(_ natal: NatalBaZi) -> [PillarSlice] {
        [
            .init(name: "年", stem: natal.yearStem, branch: natal.yearBranch, label: natal.yearLabel),
            .init(name: "月", stem: natal.monthStem, branch: natal.monthBranch, label: natal.monthLabel),
            .init(name: "日", stem: natal.dayMasterStem, branch: natal.dayBranch, label: natal.dayLabel),
            .init(name: "時", stem: natal.hourStem, branch: natal.hourBranch, label: natal.hourLabel),
        ]
    }

    private static func pillarOrder(_ a: String, _ b: String) -> Bool {
        let order = ["年": 0, "月": 1, "日": 2, "時": 3]
        return (order[a] ?? 9) < (order[b] ?? 9)
    }

    // MARK: - Matchers

    private static func matchTianYi(dayStem: String, pillars: [PillarSlice]) -> [ShenShaHit] {
        let map: [String: Set<String>] = [
            "甲": ["丑", "未"], "戊": ["丑", "未"],
            "乙": ["子", "申"], "己": ["子", "申"],
            "丙": ["亥", "酉"], "丁": ["亥", "酉"],
            "壬": ["卯", "巳"], "癸": ["卯", "巳"],
            "庚": ["寅", "午"], "辛": ["寅", "午"],
        ]
        guard let targets = map[dayStem] else { return [] }
        return hitsOnBranches(kind: .tianYi, targets: targets, pillars: pillars)
    }

    private static func matchWenChang(dayStem: String, pillars: [PillarSlice]) -> [ShenShaHit] {
        let map: [String: String] = [
            "甲": "巳", "乙": "午", "丙": "申", "戊": "申",
            "丁": "酉", "己": "酉", "庚": "亥", "辛": "子",
            "壬": "寅", "癸": "卯",
        ]
        guard let target = map[dayStem] else { return [] }
        return hitsOnBranches(kind: .wenChang, targets: [target], pillars: pillars)
    }

    private static func matchTianDe(monthBranch: String, pillars: [PillarSlice]) -> [ShenShaHit] {
        let map: [String: String] = [
            "寅": "丁", "卯": "申", "辰": "壬", "巳": "辛",
            "午": "亥", "未": "甲", "申": "癸", "酉": "寅",
            "戌": "丙", "亥": "乙", "子": "巳", "丑": "庚",
        ]
        guard let token = map[monthBranch] else { return [] }
        return hitsOnToken(kind: .tianDe, token: token, pillars: pillars)
    }

    private static func matchYueDe(monthBranch: String, pillars: [PillarSlice]) -> [ShenShaHit] {
        let map: [String: String] = [
            "寅": "丙", "午": "丙", "戌": "丙",
            "申": "壬", "子": "壬", "辰": "壬",
            "亥": "甲", "卯": "甲", "未": "甲",
            "巳": "庚", "酉": "庚", "丑": "庚",
        ]
        guard let stem = map[monthBranch] else { return [] }
        return hitsOnToken(kind: .yueDe, token: stem, pillars: pillars)
    }

    private static func matchLu(dayStem: String, pillars: [PillarSlice]) -> [ShenShaHit] {
        let map: [String: String] = [
            "甲": "寅", "乙": "卯", "丙": "巳", "丁": "午",
            "戊": "巳", "己": "午", "庚": "申", "辛": "酉",
            "壬": "亥", "癸": "子",
        ]
        guard let target = map[dayStem] else { return [] }
        return hitsOnBranches(kind: .lu, targets: [target], pillars: pillars)
    }

    private static func matchYangRen(dayStem: String, pillars: [PillarSlice]) -> [ShenShaHit] {
        let map: [String: String] = [
            "甲": "卯", "乙": "寅", "丙": "午", "丁": "巳",
            "戊": "午", "己": "巳", "庚": "酉", "辛": "申",
            "壬": "子", "癸": "亥",
        ]
        guard let target = map[dayStem] else { return [] }
        return hitsOnBranches(kind: .yangRen, targets: [target], pillars: pillars)
    }

    private static func matchSanHeStar(
        kind: ShenShaKind,
        map: [String: String],
        referenceBranches: [String],
        pillars: [PillarSlice]
    ) -> [ShenShaHit] {
        var targets = Set<String>()
        for branch in referenceBranches {
            if let t = map[branch] { targets.insert(t) }
        }
        guard !targets.isEmpty else { return [] }
        return hitsOnBranches(kind: kind, targets: targets, pillars: pillars)
    }

    private static func matchKongWang(dayLabel: String, pillars: [PillarSlice]) -> [ShenShaHit] {
        guard dayLabel.count == 2,
              let stem = dayLabel.first.map(String.init),
              let branch = dayLabel.last.map(String.init),
              let si = GanZhi.stemsZh.firstIndex(of: stem),
              let bi = GanZhi.branchesZh.firstIndex(of: branch)
        else { return [] }
        let day = GanZhi(stemIndex: si, branchIndex: bi)
        let empties: Set<String> = {
            switch day.sexagenaryIndex / 10 {
            case 0: return ["戌", "亥"]
            case 1: return ["申", "酉"]
            case 2: return ["午", "未"]
            case 3: return ["辰", "巳"]
            case 4: return ["寅", "卯"]
            default: return ["子", "丑"]
            }
        }()
        return hitsOnBranches(kind: .kongWang, targets: empties, pillars: pillars)
    }

    private static func matchHongLuanTianXi(yearBranch: String, pillars: [PillarSlice]) -> [ShenShaHit] {
        let hongMap: [String: String] = [
            "子": "卯", "丑": "寅", "寅": "丑", "卯": "子",
            "辰": "亥", "巳": "戌", "午": "酉", "未": "申",
            "申": "未", "酉": "午", "戌": "巳", "亥": "辰",
        ]
        guard let hong = hongMap[yearBranch],
              let hongIdx = GanZhi.branchesZh.firstIndex(of: hong)
        else { return [] }
        let tianXi = GanZhi.branchesZh[(hongIdx + 6) % 12]
        return hitsOnBranches(kind: .hongLuan, targets: [hong], pillars: pillars)
            + hitsOnBranches(kind: .tianXi, targets: [tianXi], pillars: pillars)
    }

    private static func matchKuiGang(dayLabel: String) -> [ShenShaHit] {
        let set: Set<String> = ["庚辰", "庚戌", "壬辰", "戊戌"]
        guard set.contains(dayLabel) else { return [] }
        return [ShenShaHit(kind: .kuiGang, pillars: ["日"], anchor: dayLabel)]
    }

    private static func hitsOnBranches(
        kind: ShenShaKind,
        targets: Set<String>,
        pillars: [PillarSlice]
    ) -> [ShenShaHit] {
        pillars.compactMap { p in
            guard targets.contains(p.branch) else { return nil }
            return ShenShaHit(kind: kind, pillars: [p.name], anchor: p.branch)
        }
    }

    private static func hitsOnToken(
        kind: ShenShaKind,
        token: String,
        pillars: [PillarSlice]
    ) -> [ShenShaHit] {
        pillars.compactMap { p in
            if p.stem == token || p.branch == token {
                return ShenShaHit(kind: kind, pillars: [p.name], anchor: token)
            }
            return nil
        }
    }
}
