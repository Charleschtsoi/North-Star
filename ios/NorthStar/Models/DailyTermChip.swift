import Foundation

/// One tappable jargon chip under today's Daily insight (NS-95).
///
/// Chips deepen curiosity without rewriting the prose card — unmarked text
/// stays readable. Cap is enforced by ``DailyTermChipMatcher``.
struct DailyTermChip: Identifiable, Equatable, Sendable {
    /// Stable glossary / routing key (reuses NS-69 / NS-47).
    let glossaryKey: String
    /// Display label as it appears in (or near) the insight copy.
    let display: String

    var id: String { "\(glossaryKey)|\(display)" }
}

/// Sheet payload for a ≤60-second 「這是什麼」 explain (NS-95).
struct DailyTermExplain: Equatable, Sendable {
    let title: String
    /// Plain-language 繁中 explain (≤ ``DailyTermLibrary.maxExplainZhCharacters``).
    let explainZh: String
    /// Optional English secondary explain.
    let explainEn: String?
    /// One 「在你盤上」 grounding line when a chart fact exists.
    let groundingZh: String?
    let groundingEn: String?
    let glossaryKey: String
    /// Optional NS-68 path module for 「學多一點」.
    let exploreModuleId: String?
    /// True when CMS / template is missing — calm stub only.
    let isMissingStub: Bool

    var explainZhCharacterCount: Int { explainZh.count }

    var isWithinLengthBudget: Bool {
        explainZhCharacterCount <= DailyTermLibrary.maxExplainZhCharacters
    }

    func explain(language: AppPreferencesStore.Language) -> String {
        if language == .en, let explainEn, !explainEn.isEmpty {
            return explainEn
        }
        return explainZh
    }

    func grounding(language: AppPreferencesStore.Language) -> String? {
        if language == .en, let groundingEn, !groundingEn.isEmpty {
            return groundingEn
        }
        return groundingZh
    }
}

/// Localization keys / chrome for Daily term chips (NS-95).
enum DailyTermChipKeys {
    static let sheetTitlePrefix = "daily_term.sheet_prefix"
    static let groundingLabel = "daily_term.grounding_label"
    static let learnMore = "daily_term.learn_more"
    static let learnMoreEn = "daily_term.learn_more_en"
    static let dismiss = "daily_term.dismiss"
    static let missingStub = "daily_term.missing_stub"
    static let a11yChipFormat = "daily_term.a11y_chip"

    static let all: [String] = [
        sheetTitlePrefix, groundingLabel, learnMore, learnMoreEn, dismiss, missingStub, a11yChipFormat,
    ]
}

/// Bilingual chrome for 「這是什麼」 chips / sheet (繁中 primary).
enum DailyTermChipL10n {
    private static let zhHant: [String: String] = [
        DailyTermChipKeys.sheetTitlePrefix: "這是什麼",
        DailyTermChipKeys.groundingLabel: "在你盤上",
        DailyTermChipKeys.learnMore: "學多一點",
        DailyTermChipKeys.learnMoreEn: "Learn a bit more",
        // NS-149 — shared finite close (replaces 「知道了」).
        DailyTermChipKeys.dismiss: ExploreSessionClose.SoftCopy.enoughZh,
        DailyTermChipKeys.missingStub: "之後會補上",
        DailyTermChipKeys.a11yChipFormat: "這是什麼：%@",
    ]

    private static let en: [String: String] = [
        DailyTermChipKeys.sheetTitlePrefix: "What is this",
        DailyTermChipKeys.groundingLabel: "On your chart",
        DailyTermChipKeys.learnMore: "學多一點",
        DailyTermChipKeys.learnMoreEn: "Learn a bit more",
        DailyTermChipKeys.dismiss: ExploreSessionClose.SoftCopy.enoughEn,
        DailyTermChipKeys.missingStub: "We'll fill this in later",
        DailyTermChipKeys.a11yChipFormat: "What is this: %@",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }

    /// VoiceOver chip label — always Traditional Chinese product phrasing per AC.
    static func accessibilityChipLabel(term: String) -> String {
        String(format: zhHant[DailyTermChipKeys.a11yChipFormat] ?? "這是什麼：%@", term)
    }

    static func learnMoreCTA(language: AppPreferencesStore.Language) -> String {
        language == .en
            ? string(DailyTermChipKeys.learnMoreEn, language: .en)
            : string(DailyTermChipKeys.learnMore, language: .zhHant)
    }
}

/// Curated explain templates + matcher for Daily jargon chips (NS-95).
///
/// Prefer templated v1 copy over live LLM for safety (NS-40 tone). AI paraphrase
/// can land later behind the same allowlist.
enum DailyTermLibrary {
    /// Acceptance: explain body ≤ 120 繁中 characters.
    static let maxExplainZhCharacters = 120
    /// Cap chips per Daily insight card.
    static let maxChipsPerCard = 3

    /// Calm missing stub — never error spam or fear filler.
    static let missingStubZh = "之後會補上"
    static let missingStubEn = "We'll fill this in later."

    /// Copy bans inside explain sheets (threat / guarantee / superstition upsell).
    static let bannedFragments: [String] = [
        "大凶", "倒霉", "必病", "必死", "保證發財", "包治", "開運商品", "改命商品",
        "破財難免", "血光之災", "如果不買",
    ]

    private struct Template: Equatable {
        let glossaryKey: String
        let displayAliases: [String]
        let explainZh: String
        let explainEn: String
        let exploreModuleId: String?
    }

    /// Known jargon → agency / self-understanding explain (繁中 ≤ 120).
    private static let templates: [Template] = [
        .init(
            glossaryKey: "ziwei.sihua.化忌",
            displayAliases: ["化忌"],
            explainZh: "化忌像一盞提醒燈：注意力被拉向某處，容易卡住或反覆想。不是判決，是請你放慢、先看清自己卡在哪。",
            explainEn: "Hua Ji is a reminder light — attention sticks. Not a verdict; a cue to slow down and name where you feel stuck.",
            exploreModuleId: "sihua_intro"
        ),
        .init(
            glossaryKey: "ziwei.sihua.化祿",
            displayAliases: ["化祿"],
            explainZh: "化祿偏資源與流動。今天適合把一件好事落地，不必一次收成全部；先認領你真正想養的那一寸。",
            explainEn: "Hua Lu leans toward resources in motion. Land one good thing — claim the inch you actually want to grow.",
            exploreModuleId: "sihua_intro"
        ),
        .init(
            glossaryKey: "ziwei.sihua.化權",
            displayAliases: ["化權"],
            explainZh: "化權談主權與推進力。適合釐清「我決定什麼」，而不是硬壓別人。權在邊界，不在嗓門。",
            explainEn: "Hua Quan is about agency. Clarify what you decide — power lives in boundaries, not volume.",
            exploreModuleId: "sihua_intro"
        ),
        .init(
            glossaryKey: "ziwei.sihua.化科",
            displayAliases: ["化科"],
            explainZh: "化科偏名聲與清明。適合把話說清楚、把標準寫下來。光亮之後，記得給自己留一點陰影休息。",
            explainEn: "Hua Ke favors clarity and reputation. Name standards clearly — then leave yourself shade to rest.",
            exploreModuleId: "sihua_intro"
        ),
        .init(
            glossaryKey: "ziwei.sihua",
            displayAliases: ["四化"],
            explainZh: "四化是飛星疊加：祿權科忌四種語氣。它們改變宮位的「怎麼動」，不是替你下判決。",
            explainEn: "Sihua overlays four tones of motion on a palace — how energy moves, not a verdict about you.",
            exploreModuleId: "sihua_intro"
        ),
        .init(
            glossaryKey: "ziwei.palace.夫妻",
            displayAliases: ["夫妻宮", "夫妻"],
            explainZh: "夫妻宮談親近關係的節奏——伴侶、合夥、親密契約。今天適合覺察互動，不是替誰定罪。",
            explainEn: "The Spouse palace is about intimate rhythm — partnership and closeness. Notice the dance; don’t convict anyone.",
            exploreModuleId: "palace_roles"
        ),
        .init(
            glossaryKey: "ziwei.palace.命宮",
            displayAliases: ["命宮"],
            explainZh: "命宮是你這張盤的主調。主星像性格底色：先認識自己怎麼運作，比急著預測外界更有用。",
            explainEn: "The Life palace sets your chart’s tone. Meet how you operate before forecasting the world.",
            exploreModuleId: "palace_roles"
        ),
        .init(
            glossaryKey: "ziwei.palace.官祿",
            displayAliases: ["官祿宮", "事業宮", "官祿", "事業"],
            explainZh: "官祿宮談工作與公開角色。適合檢視「我今天怎麼出場」，而不是用成敗替自己打分數。",
            explainEn: "Career palace is about public role. Ask how you show up today — not a pass/fail score.",
            exploreModuleId: "palace_roles"
        ),
        .init(
            glossaryKey: "ziwei.palace.財帛",
            displayAliases: ["財帛宮", "財帛"],
            explainZh: "財帛宮談資源進出與價值交換。今天適合數清楚一筆進出，而不是用恐懼驅動消費或囤積。",
            explainEn: "Wealth palace is resource flow. Count one clear in/out — don’t let fear drive spending or hoarding.",
            exploreModuleId: "palace_roles"
        ),
        .init(
            glossaryKey: "ziwei.palace.遷移",
            displayAliases: ["遷移宮", "遷移"],
            explainZh: "遷移宮談外出、場域轉換與外在刺激。適合問「換場地會不會讓我更清楚」，不是禁足令。",
            explainEn: "Travel palace is about place-change. Ask whether a new setting clarifies you — not a travel ban.",
            exploreModuleId: "palace_roles"
        ),
        .init(
            glossaryKey: "bazi.day_master",
            displayAliases: ["日主"],
            explainZh: "日主是八字的「我」。流日與它相生相剋時，像天氣對體質——可調整節奏，不是命運宣判。",
            explainEn: "Day Master is the “I” of BaZi. Day stems interact like weather on a body — adjust pace, don’t declare fate.",
            exploreModuleId: "day_master_wuxing"
        ),
        .init(
            glossaryKey: "bazi.wuxing",
            displayAliases: ["五行"],
            explainZh: "五行描述能量節奏：木火土金水。失衡時先調作息與選擇，而不是用恐嚇式「缺什麼就買什麼」。",
            explainEn: "Five Elements describe rhythm. When off-balance, adjust choices — never “buy what you lack.”",
            exploreModuleId: "day_master_wuxing"
        ),
        .init(
            glossaryKey: "bazi.ganzhi",
            displayAliases: ["干支", "天干地支"],
            explainZh: "干支是時間的坐標。流日干支像今日天氣標籤——用來對照你的日主，協助選節奏。",
            explainEn: "Stem–branch is a time coordinate. Today’s pillar is weather for your Day Master — choose a pace.",
            exploreModuleId: "day_master_wuxing"
        ),
        .init(
            glossaryKey: "ziwei.fourteen_stars",
            displayAliases: ["十四主星", "主星"],
            explainZh: "十四主星是紫微的主角群。每位主星有性格傾向；落在不同宮，表達方式會變，仍是認識自己的語言。",
            explainEn: "The fourteen majors are Zi Wei’s lead cast. Placement changes expression — still a language for self-knowing.",
            exploreModuleId: "major_stars"
        ),
        .init(
            glossaryKey: "ziwei.twelve_palaces",
            displayAliases: ["十二宮"],
            explainZh: "十二宮把人生切成十二個場域。看流日入哪一宮，是問「今天能量落在哪個生活角落」。",
            explainEn: "Twelve palaces slice life into domains. Ask which corner of life today’s energy visits.",
            exploreModuleId: "palace_roles"
        ),
        // Stem clash phrase (Spec §4.2 example: 丙火沖壬水)
        .init(
            glossaryKey: "bazi.ganzhi",
            displayAliases: ["丙火沖壬水", "沖壬水"],
            explainZh: "「沖」像兩股氣流對吹：容易急著說服或被說服。先稳住自己的方向，再決定要不要交鋒。",
            explainEn: "A clash is crosswinds — easy to rush persuasion. Steady your own direction before engaging.",
            exploreModuleId: "day_master_wuxing"
        ),
    ]

    /// Fourteen majors — short agency explains (reuses ziwei.star.* keys).
    private static let majorStarExplains: [(String, String, String)] = [
        ("紫微", "紫微偏尊貴與中心感。適合把責任收斂成一件可完成的事，而不是同時當所有人的軸心。",
         "Zi Wei favors centered dignity. Hold one finishable responsibility — not every axis at once."),
        ("天機", "天機善變通與謀劃。今天適合排出優先序；想太多時，先寫下一件最小下一步。",
         "Tian Ji plans and pivots. List priorities — when overthinking, write one smallest next step."),
        ("太陽", "太陽帶來照亮與公開。適合表達與給予，也記得替自己留陰影，避免燃燒殆盡。",
         "The Sun illuminates and publishes. Speak and give — leave yourself shade so you don’t burn out."),
        ("武曲", "武曲務實剛硬。適合處理數字、承諾與界線；剛不是冷，是把話說到可執行。",
         "Wu Qu is practical steel. Handle numbers and boundaries — firm means actionable, not cold."),
        ("天同", "天同喜安穩與溫柔節奏。適合修復與休息；快樂可以很小，仍然真實。",
         "Tian Tong prefers gentle pace. Rest and repair — joy can be small and still real."),
        ("廉貞", "廉貞情感濃、原則強。適合誠實面對慾望與界線，而不是用戲劇替換溝通。",
         "Lian Zhen feels deeply and holds principle. Meet desire and boundaries with honesty, not drama."),
        ("天府", "天府像庫藏：穩、守、整合。適合盤點既有資源，再決定要不要開新線。",
         "Tian Fu is a treasury — steady, integrating. Inventory what you have before opening new lines."),
        ("太陰", "太陰內斂細膩。適合照顧感受與夜晚節奏；敏感是資訊，不是弱點標籤。",
         "Tai Yin is inward and fine-grained. Tend feelings and night rhythm — sensitivity is data, not weakness."),
        ("貪狼", "貪狼慾望與魅力並存。適合選一個想要的方向，而不是同時追逐所有刺激。",
         "Tan Lang holds desire and charm. Pick one wanted direction instead of chasing every spark."),
        ("巨門", "巨門擅長言語與明辨。適合把話說清楚；尖銳時先問「我想澄清什麼」。",
         "Ju Men clarifies with words. When sharp, ask what you actually want to make clear."),
        ("天相", "天相重禮儀與協助。適合當橋樑；記得自己也需要被照顧，不是永遠只服務別人。",
         "Tian Xiang mediates with grace. Be a bridge — and remember you also need care."),
        ("天梁", "天梁帶清高與照顧。適合給建議或守原則；先確認對方需要的是陪伴還是答案。",
         "Tian Liang advises and upholds. Check whether they need company or an answer first."),
        ("七殺", "七殺行動快、壓力感強。適合聚焦一場挑戰；鋒芒用來開路，不是用來傷自己。",
         "Qi Sha moves fast under pressure. Aim one challenge — edge opens roads, it shouldn’t cut you."),
        ("破軍", "破軍擅破舊立新。適合結束一件過期的事；破壞之後，記得留下可重建的空地。",
         "Po Jun breaks stale patterns. End one expired thing — leave ground you can rebuild on."),
    ]

    private static var templateByKey: [String: Template] {
        Dictionary(uniqueKeysWithValues: templates.map { ($0.glossaryKey, $0) })
    }

    private static var aliasIndex: [(alias: String, key: String)] {
        var rows: [(String, String)] = []
        for t in templates {
            for a in t.displayAliases {
                rows.append((a, t.glossaryKey))
            }
        }
        for (name, _, _) in majorStarExplains {
            rows.append((name, "ziwei.star.\(name)"))
        }
        // Longer aliases first so 「夫妻宮」 wins over 「夫妻」.
        return rows.sorted { $0.0.count > $1.0.count }
    }

    /// Extract ≤ ``maxChipsPerCard`` chips from Daily insight prose.
    static func chips(
        in guidance: DailyGuidance,
        maxCount: Int = maxChipsPerCard
    ) -> [DailyTermChip] {
        let prose = [guidance.headline, guidance.body, guidance.focus, guidance.invitation]
            .joined(separator: "\n")
        return DailyTermChipMatcher.match(in: prose, maxCount: maxCount)
    }

    /// Build explain sheet content for a chip, optionally grounded in chart identity.
    static func explain(
        for chip: DailyTermChip,
        identity: DualIdentitySummary? = nil,
        dayMasterLabelZh: String? = nil,
        liuriPalaceName: String? = nil
    ) -> DailyTermExplain {
        let catalog = ChartExploreCatalog.term(forKey: chip.glossaryKey)
        let template = templateByKey[chip.glossaryKey] ?? starTemplate(for: chip.glossaryKey)

        let explainZh: String
        let explainEn: String?
        let isMissing: Bool
        if let template {
            explainZh = template.explainZh
            explainEn = template.explainEn
            isMissing = false
        } else if let star = majorStarExplain(forKey: chip.glossaryKey) {
            explainZh = star.zh
            explainEn = star.en
            isMissing = false
        } else {
            explainZh = missingStubZh
            explainEn = missingStubEn
            isMissing = true
        }

        assertNoBannedCopy(explainZh)

        let grounding = groundingLine(
            chip: chip,
            identity: identity,
            dayMasterLabelZh: dayMasterLabelZh ?? identity?.dayMaster,
            liuriPalaceName: liuriPalaceName
        )

        return DailyTermExplain(
            title: chip.display,
            explainZh: explainZh,
            explainEn: explainEn,
            groundingZh: grounding?.zh,
            groundingEn: grounding?.en,
            glossaryKey: chip.glossaryKey,
            exploreModuleId: template?.exploreModuleId ?? catalog?.exploreModuleId,
            isMissingStub: isMissing
        )
    }

    /// Whether explain copy contains banned threat / upsell fragments.
    static func containsBannedFragment(_ text: String) -> Bool {
        bannedFragments.contains { text.contains($0) }
    }

    // MARK: - Internals

    private static func starTemplate(for key: String) -> Template? {
        guard key.hasPrefix("ziwei.star.") else { return nil }
        let name = String(key.dropFirst("ziwei.star.".count))
        guard let hit = majorStarExplains.first(where: { $0.0 == name }) else { return nil }
        return Template(
            glossaryKey: key,
            displayAliases: [name],
            explainZh: hit.1,
            explainEn: hit.2,
            exploreModuleId: "major_stars"
        )
    }

    private static func majorStarExplain(forKey key: String) -> (zh: String, en: String)? {
        guard key.hasPrefix("ziwei.star.") else { return nil }
        let name = String(key.dropFirst("ziwei.star.".count))
        guard let hit = majorStarExplains.first(where: { $0.0 == name }) else { return nil }
        return (hit.1, hit.2)
    }

    private static func assertNoBannedCopy(_ text: String) {
        #if DEBUG
        assert(!containsBannedFragment(text), "NS-95 explain contains banned fragment: \(text)")
        #endif
    }

    private static func groundingLine(
        chip: DailyTermChip,
        identity: DualIdentitySummary?,
        dayMasterLabelZh: String?,
        liuriPalaceName: String?
    ) -> (zh: String, en: String)? {
        let dm = (dayMasterLabelZh ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let ming = identity.map { DualIdentitySummary.mingLabel(from: $0.mingGongStars) } ?? ""
        let starName: String? = {
            if chip.glossaryKey.hasPrefix("ziwei.star.") {
                return String(chip.glossaryKey.dropFirst("ziwei.star.".count))
            }
            return nil
        }()

        if let starName, let identity, identity.mingGongStars.contains(starName) {
            return (
                "在你盤上：\(starName)是你命宮主星之一",
                "On your chart: \(starName) sits among your Life-palace majors"
            )
        }

        if chip.glossaryKey.contains("palace"), let palace = liuriPalaceName, !palace.isEmpty {
            return (
                "在你盤上：今日流日入\(palace)",
                "On your chart: today’s transit activates \(palace)"
            )
        }

        if chip.glossaryKey == "bazi.day_master" || chip.glossaryKey == "bazi.wuxing" || chip.glossaryKey == "bazi.ganzhi",
           !dm.isEmpty {
            return (
                "在你盤上：你的日主是\(dm)",
                "On your chart: your Day Master is \(dm)"
            )
        }

        if !dm.isEmpty, !ming.isEmpty, ming != "命宮" {
            return (
                "在你盤上：\(dm) · \(ming)",
                "On your chart: \(dm) · \(ming)"
            )
        }

        if !dm.isEmpty {
            return (
                "在你盤上：你的日主是\(dm)",
                "On your chart: your Day Master is \(dm)"
            )
        }

        return nil
    }

    /// Alias table for the matcher (tests / Linux smoke).
    static var matcherAliases: [(alias: String, key: String)] { aliasIndex }

    /// All curated explain bodies for length / ban tests.
    static var allExplainBodiesZh: [String] {
        templates.map(\.explainZh) + majorStarExplains.map(\.1) + [missingStubZh]
    }
}

/// Scans Daily insight prose for known jargon and returns capped chips (NS-95).
enum DailyTermChipMatcher {
    /// Match known terms; longer aliases win; non-overlapping; max ``maxCount``.
    static func match(in prose: String, maxCount: Int = DailyTermLibrary.maxChipsPerCard) -> [DailyTermChip] {
        guard maxCount > 0, !prose.isEmpty else { return [] }
        var occupied = Set<Int>()
        var chips: [DailyTermChip] = []

        for (alias, key) in DailyTermLibrary.matcherAliases {
            guard chips.count < maxCount else { break }
            guard let range = firstFreeRange(of: alias, in: prose, occupied: occupied) else { continue }
            for i in range { occupied.insert(i) }
            chips.append(DailyTermChip(glossaryKey: key, display: alias))
        }
        return chips
    }

    private static func firstFreeRange(
        of needle: String,
        in haystack: String,
        occupied: Set<Int>
    ) -> Range<Int>? {
        guard !needle.isEmpty else { return nil }
        var search = haystack.startIndex
        while search < haystack.endIndex,
              let found = haystack.range(of: needle, range: search..<haystack.endIndex) {
            let start = haystack.distance(from: haystack.startIndex, to: found.lowerBound)
            let end = start + needle.count
            let indices = start..<end
            if indices.allSatisfy({ !occupied.contains($0) }) {
                return indices
            }
            search = found.upperBound
        }
        return nil
    }
}
