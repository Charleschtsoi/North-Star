import Foundation

/// 藏干 + 日主強弱 — parity with `backend/engine/bazi/strength.py` (NS-10 / NS-12).
enum DayMasterStrengthEngine {
    struct FiveElementScores: Equatable, Sendable {
        let raw: [String: Double]
        let ratios: [String: Double]
        let totalRaw: Double
    }

    struct Result: Equatable, Sendable {
        let dayMaster: String
        let elementZh: String
        let seasonPhaseZh: String
        let deLing: Double
        let deDi: Double
        let deShi: Double
        let total: Double
        let labelZh: String
        let labelKey: String
        let fiveElements: FiveElementScores
        let rulesZh: String
    }

    static let elementsZh = ["木", "火", "土", "金", "水"]

    static let branchHiddenStems: [String: [String]] = [
        "子": ["癸"],
        "丑": ["己", "癸", "辛"],
        "寅": ["甲", "丙", "戊"],
        "卯": ["乙"],
        "辰": ["戊", "乙", "癸"],
        "巳": ["丙", "庚", "戊"],
        "午": ["丁", "己"],
        "未": ["己", "丁", "乙"],
        "申": ["庚", "壬", "戊"],
        "酉": ["辛"],
        "戌": ["戊", "辛", "丁"],
        "亥": ["壬", "甲"],
    ]

    private static let hiddenWeights: [Int: [Double]] = [
        1: [1.0],
        2: [0.7, 0.3],
        3: [0.60, 0.30, 0.10],
    ]

    /// Month branch → (旺, 相, 休, 囚, 死).
    private static let seasonTable: [String: [String]] = [
        "寅": ["木", "火", "水", "金", "土"],
        "卯": ["木", "火", "水", "金", "土"],
        "巳": ["火", "土", "木", "水", "金"],
        "午": ["火", "土", "木", "水", "金"],
        "申": ["金", "水", "土", "火", "木"],
        "酉": ["金", "水", "土", "火", "木"],
        "亥": ["水", "木", "金", "土", "火"],
        "子": ["水", "木", "金", "土", "火"],
        "辰": ["土", "金", "火", "木", "水"],
        "戌": ["土", "金", "火", "木", "水"],
        "丑": ["土", "金", "火", "木", "水"],
        "未": ["土", "金", "火", "木", "水"],
    ]

    private static let seasonPoints: [String: Double] = [
        "旺": 3.0, "相": 1.5, "休": 0.0, "囚": -1.0, "死": -2.0,
    ]

    private static let seasonRank = ["旺", "相", "休", "囚", "死"]

    static func hiddenStemWeights(branch: String) -> [(stem: String, weight: Double)] {
        guard let stems = branchHiddenStems[branch],
              let weights = hiddenWeights[stems.count]
        else { return [] }
        return zip(stems, weights).map { ($0, $1) }
    }

    static func seasonPhase(monthBranch: String, elementZh: String) -> String {
        guard let order = seasonTable[monthBranch],
              let idx = order.firstIndex(of: elementZh)
        else { return "休" }
        return seasonRank[idx]
    }

    static func classify(total: Double) -> (labelZh: String, labelKey: String) {
        if total >= 4.5 { return ("身強", "strong") }
        if total >= 2.0 { return ("偏強", "somewhat_strong") }
        if total >= 0.0 { return ("中和", "balanced") }
        if total > -2.0 { return ("偏弱", "somewhat_weak") }
        return ("身弱", "weak")
    }

    static func analyze(natal: NatalBaZi) -> Result {
        let dm = natal.dayMasterStem
        let element = natal.dayMasterElementZh
        let monthBranch = natal.monthBranch
        let phase = seasonPhase(monthBranch: monthBranch, elementZh: element)
        let deLing = seasonPoints[phase] ?? 0

        let branches = [natal.yearBranch, natal.monthBranch, natal.dayBranch, natal.hourBranch]
        var deDi = 0.0
        for branch in branches {
            for pair in hiddenStemWeights(branch: branch) {
                let hidEl = elementOfStem(pair.stem)
                guard hidEl == element else { continue }
                deDi += pair.weight * 2.0
                if pair.stem == dm { deDi += 0.5 }
            }
        }

        var deShi = 0.0
        for stem in [natal.yearStem, natal.monthStem, natal.hourStem] {
            let group = TenGods.group(of: TenGods.name(dayMasterStem: dm, otherStem: stem))
            if group == "比劫" { deShi += 1.0 }
            else if group == "印綬" { deShi += 0.8 }
        }

        let total = deLing + deDi + deShi
        let classed = classify(total: total)
        let five = scoreFiveElements(natal: natal)

        return Result(
            dayMaster: dm,
            elementZh: element,
            seasonPhaseZh: phase,
            deLing: deLing,
            deDi: deDi,
            deShi: deShi,
            total: total,
            labelZh: classed.labelZh,
            labelKey: classed.labelKey,
            fiveElements: five,
            rulesZh: """
            得令: 月支旺相休囚死 (旺+3/相+1.5/休0/囚-1/死-2); \
            得地: 地支藏干同五行×2 (+同干+0.5); \
            得勢: 年月時干 比劫+1 / 印綬+0.8; \
            閾值: ≥4.5身強 / ≥2偏強 / ≥0中和 / >-2偏弱 / ≤-2身弱
            """
        )
    }

    static func scoreFiveElements(natal: NatalBaZi) -> FiveElementScores {
        var raw = Dictionary(uniqueKeysWithValues: elementsZh.map { ($0, 0.0) })
        let stems = [natal.yearStem, natal.monthStem, natal.dayMasterStem, natal.hourStem]
        let branches = [natal.yearBranch, natal.monthBranch, natal.dayBranch, natal.hourBranch]
        for stem in stems {
            raw[elementOfStem(stem), default: 0] += 1.0
        }
        for branch in branches {
            for pair in hiddenStemWeights(branch: branch) {
                raw[elementOfStem(pair.stem), default: 0] += pair.weight
            }
        }
        let total = raw.values.reduce(0, +)
        let ratios = Dictionary(uniqueKeysWithValues: elementsZh.map { el in
            (el, total > 0 ? (raw[el] ?? 0) / total : 0)
        })
        return FiveElementScores(raw: raw, ratios: ratios, totalRaw: total)
    }

    private static func elementOfStem(_ stem: String) -> String {
        guard let idx = GanZhi.stemsZh.firstIndex(of: stem) else { return "木" }
        return GanZhi.stemElementsZh[idx]
    }
}

/// 喜用神 from 日主強弱 (NS-12) — wellness tone, not fate verdicts.
enum YongShenEngine {
    struct Advice: Equatable, Sendable {
        let strengthLabelZh: String
        let usefulGroups: [String]
        let usefulElements: [String]
        let drainGroups: [String]
        let summary: String
        let practice: String
        let glossaryKey: String
    }

    private static let produces: [String: String] = [
        "木": "火", "火": "土", "土": "金", "金": "水", "水": "木",
    ]
    private static let controls: [String: String] = [
        "木": "土", "土": "水", "水": "火", "火": "金", "金": "木",
    ]
    private static let producedBy: [String: String] = [
        "火": "木", "土": "火", "金": "土", "水": "金", "木": "水",
    ]

    static func advice(for strength: DayMasterStrengthEngine.Result) -> Advice {
        let el = strength.elementZh
        let peer = el
        let resource = producedBy[el] ?? "水"
        let output = produces[el] ?? "火"
        let wealth = controls[el] ?? "土"
        let power: String = {
            for (k, v) in controls where v == el { return k }
            return "金"
        }()

        switch strength.labelZh {
        case "身強", "偏強":
            return Advice(
                strengthLabelZh: strength.labelZh,
                usefulGroups: ["食傷", "財才", "官殺"],
                usefulElements: [output, wealth, power],
                drainGroups: ["比劫", "印綬"],
                summary: """
                日主\(strength.labelZh)（月令\(strength.seasonPhaseZh)）。\
                喜用偏「泄、耗、剋」。力氣偏多時，若再只疊助力，容易變成衝撞與耗損。
                """,
                practice: "把衝勁變成可交付的作品與界線。不收官就繼續加任務，疲勞與衝突會先來。",
                glossaryKey: "yong_shen_strong"
            )
        case "身弱", "偏弱":
            return Advice(
                strengthLabelZh: strength.labelZh,
                usefulGroups: ["印綬", "比劫"],
                usefulElements: [resource, peer],
                drainGroups: ["官殺", "財才", "食傷"],
                summary: """
                日主\(strength.labelZh)（月令\(strength.seasonPhaseZh)）。\
                喜用偏「生扶」。根基偏薄時硬扛責任與輸出，透支會比較明顯。
                """,
                practice: "少同時開太多戰場。睡不夠、沒支持還硬衝，身體與情緒通常先報警。",
                glossaryKey: "yong_shen_weak"
            )
        default:
            return Advice(
                strengthLabelZh: strength.labelZh,
                usefulGroups: ["印綬", "食傷"],
                usefulElements: [resource, output],
                drainGroups: [],
                summary: """
                日主\(strength.labelZh)（月令\(strength.seasonPhaseZh)）。\
                宜微調平衡。只進不出或只出不養，兩邊都容易失衡。
                """,
                practice: "每周留一塊充電時間，再留一塊創作或表達出口。缺一邊，另一邊也會歪。",
                glossaryKey: "yong_shen_balanced"
            )
        }
    }
}

/// 格局 from 月令本氣 → 十神 (NS-12 MVP).
enum GeJuEngine {
    struct Result: Equatable, Sendable {
        let nameZh: String
        let monthMainQiStem: String
        let tenGodZh: String
        let basisZh: String
        let summary: String
        let practice: String
        let glossaryKey: String
    }

    /// 臨官（祿）位 — for 建祿格 naming.
    private static let luBranch: [String: String] = [
        "甲": "寅", "乙": "卯", "丙": "巳", "丁": "午",
        "戊": "巳", "己": "午", "庚": "申", "辛": "酉",
        "壬": "亥", "癸": "子",
    ]

    /// 羊刃位.
    private static let yangRenBranch: [String: String] = [
        "甲": "卯", "乙": "寅", "丙": "午", "丁": "巳",
        "戊": "午", "己": "巳", "庚": "酉", "辛": "申",
        "壬": "子", "癸": "亥",
    ]

    static func classify(natal: NatalBaZi) -> Result {
        let mainQi = DayMasterStrengthEngine.branchHiddenStems[natal.monthBranch]?.first
            ?? natal.monthStem
        let god = TenGods.name(dayMasterStem: natal.dayMasterStem, otherStem: mainQi)
        let name = patternName(
            dayMaster: natal.dayMasterStem,
            monthBranch: natal.monthBranch,
            tenGod: god
        )
        let copy = glossary(for: name, tenGod: god)
        return Result(
            nameZh: name,
            monthMainQiStem: mainQi,
            tenGodZh: god,
            basisZh: "月令\(natal.monthBranch)本氣為\(mainQi)，相對日主\(natal.dayMasterLabelZh)為\(god)",
            summary: copy.summary,
            practice: copy.practice,
            glossaryKey: copy.key
        )
    }

    private static func patternName(dayMaster: String, monthBranch: String, tenGod: String) -> String {
        switch tenGod {
        case "正官": return "正官格"
        case "七殺": return "七殺格"
        case "正財": return "正財格"
        case "偏財": return "偏財格"
        case "食神": return "食神格"
        case "傷官": return "傷官格"
        case "正印": return "正印格"
        case "偏印": return "偏印格"
        case "比肩":
            if luBranch[dayMaster] == monthBranch { return "建祿格" }
            return "月比格"
        case "劫財":
            if yangRenBranch[dayMaster] == monthBranch { return "羊刃格" }
            return "月劫格"
        default:
            return "\(tenGod)格"
        }
    }

    private static func glossary(for name: String, tenGod: String) -> (summary: String, practice: String, key: String) {
        switch name {
        case "正官格":
            return (
                "月令正官。秩序、名分與責任感是主旋律。規範可當盟友，也可能變成自我苛責。",
                "把規則寫成自己的流程。對權威尊重，也保留獨立判斷，否則容易活成別人的標準。",
                "geju_zheng_guan"
            )
        case "七殺格":
            return (
                "月令七殺。壓力與鋒芒同場。張力大，能逼出決斷，也可能逼出硬頂與反彈。",
                "用結構消化壓力。期限、清單、身體節奏。被逼時若只反彈，衝突成本會上升。",
                "geju_qi_sha"
            )
        case "正財格":
            return (
                "月令正財。踏實、可預期、重累積。穩定是優勢，執著安全感也可能變得僵。",
                "把「夠用」寫進程式。焦慮式加碼，常把穩定感反而花掉。",
                "geju_zheng_cai"
            )
        case "偏財格":
            return (
                "月令偏財。機會感強，路子活。機會多時，散財散神也比較常見。",
                "機會來時先問回收路徑。沒規則的抓取，帳會晚點算清。",
                "geju_pian_cai"
            )
        case "食神格":
            return (
                "月令食神。才情與從容。享受過程很好，不收官就容易停在半成品。",
                "節奏穩、輸出耐久。享受之外記得交一件完整的。",
                "geju_shi_shen"
            )
        case "傷官格":
            return (
                "月令傷官。見解鋒利，不服成規。表達有力，宣洩過頭也容易傷人。",
                "批評前先問：這是為了更好，還是為了出氣？出氣的話，修復比較貴。",
                "geju_shang_guan"
            )
        case "正印格":
            return (
                "月令正印。滋養、學習與被支持。吸收力好，也可能依賴輸入、遲遲不落地。",
                "把知識變成自己的判斷。一直吸收不輸出，安全感會假穩。",
                "geju_zheng_yin"
            )
        case "偏印格":
            return (
                "月令偏印。思路偏門，靈感跳躍。獨特很好，漂太遠就難驗證。",
                "落地時找一個能驗證的錨。否則靈感容易變成自我循環。",
                "geju_pian_yin"
            )
        case "建祿格":
            return (
                "月令建祿。日主得祿，自立氣象強。靠本事吃飯，也可能習慣孤軍。",
                "自主很好。長期不協作，資源與機會會變窄。",
                "geju_jian_lu"
            )
        case "羊刃格":
            return (
                "月令羊刃。行動力偏多，力道大。導向對了成事，導向偏了也傷得快。",
                "練收與節奏。鋒芒硬衝關係，代價通常先落在親近的人身上。",
                "geju_yang_ren"
            )
        case "月比格", "月劫格":
            return (
                "月令比劫。同氣并肩或競爭並存。合作能成事，較勁也容易先裂關係。",
                "分清一起做與較勁。資源歸屬說不清楚，衝突會反覆出現。",
                "geju_bi_jie"
            )
        default:
            return (
                "月令透出\(tenGod)氣象。以十神關係讀你出生季節的主旋律。",
                "格局當成提綱。它會提示常見代價，不是命運終局。",
                "geju_generic"
            )
        }
    }
}

/// Combined NS-12 chart annotations beyond 神煞.
enum ChartPatternEngine {
    struct Snapshot: Equatable, Sendable {
        let strength: DayMasterStrengthEngine.Result
        let yongShen: YongShenEngine.Advice
        let geJu: GeJuEngine.Result
    }

    static func snapshot(for natal: NatalBaZi) -> Snapshot {
        let strength = DayMasterStrengthEngine.analyze(natal: natal)
        return Snapshot(
            strength: strength,
            yongShen: YongShenEngine.advice(for: strength),
            geJu: GeJuEngine.classify(natal: natal)
        )
    }
}
