import Foundation

/// 四化 overlay + 三易合一 helpers for the 紫微 命盤 grid (NS-30).
///
/// Builds color-coded natal / 大限 / 流年 / 流月 transforms from the 中州派
/// table and rotates palace names so 流年 view can show 「三易合一」 labels.
enum SiHuaOverlayEngine {
    /// Canonical palace domain order (命→父母) — matches backend `PALACE_NAMES_ZH`.
    static let palaceNamesZh: [String] = [
        "命宮", "兄弟", "夫妻", "子女", "財帛", "疾厄",
        "遷移", "交友", "事業", "田宅", "福德", "父母",
    ]

    /// 中州派 祿權科忌 by 天干 (same table as `ziwei_sihua_reference.json`).
    static let zhongzhouByStem: [String: [String: String]] = [
        "甲": ["化祿": "廉貞", "化權": "破軍", "化科": "武曲", "化忌": "太陽"],
        "乙": ["化祿": "天機", "化權": "天梁", "化科": "紫微", "化忌": "太陰"],
        "丙": ["化祿": "天同", "化權": "天機", "化科": "文昌", "化忌": "廉貞"],
        "丁": ["化祿": "太陰", "化權": "天同", "化科": "天機", "化忌": "巨門"],
        "戊": ["化祿": "貪狼", "化權": "太陰", "化科": "右弼", "化忌": "天機"],
        "己": ["化祿": "武曲", "化權": "貪狼", "化科": "天梁", "化忌": "文曲"],
        "庚": ["化祿": "太陽", "化權": "武曲", "化科": "太陰", "化忌": "天同"],
        "辛": ["化祿": "巨門", "化權": "太陽", "化科": "文曲", "化忌": "文昌"],
        "壬": ["化祿": "天梁", "化權": "紫微", "化科": "左輔", "化忌": "武曲"],
        "癸": ["化祿": "破軍", "化權": "巨門", "化科": "太陰", "化忌": "貪狼"],
    ]

    /// 三合派 — alternate 化科 for 戊/庚/壬 (NS-48).
    static let sanheByStem: [String: [String: String]] = [
        "甲": ["化祿": "廉貞", "化權": "破軍", "化科": "武曲", "化忌": "太陽"],
        "乙": ["化祿": "天機", "化權": "天梁", "化科": "紫微", "化忌": "太陰"],
        "丙": ["化祿": "天同", "化權": "天機", "化科": "文昌", "化忌": "廉貞"],
        "丁": ["化祿": "太陰", "化權": "天同", "化科": "天機", "化忌": "巨門"],
        "戊": ["化祿": "貪狼", "化權": "太陰", "化科": "太陽", "化忌": "天機"],
        "己": ["化祿": "武曲", "化權": "貪狼", "化科": "天梁", "化忌": "文曲"],
        "庚": ["化祿": "太陽", "化權": "武曲", "化科": "天府", "化忌": "天同"],
        "辛": ["化祿": "巨門", "化權": "太陽", "化科": "文曲", "化忌": "文昌"],
        "壬": ["化祿": "天梁", "化權": "紫微", "化科": "天府", "化忌": "武曲"],
        "癸": ["化祿": "破軍", "化權": "巨門", "化科": "太陰", "化忌": "貪狼"],
    ]

    static let kindOrderZh = ["化祿", "化權", "化科", "化忌"]

    // MARK: - Layer payload

    /// One overlay layer's stem, transforms, and palace rotation by 地支 index.
    struct LayerPayload: Equatable, Sendable {
        let layer: SiHuaOverlayLayer
        let stemZh: String
        let transforms: [SiHuaOverlayMark]
        /// `branchIndex` (子=0…亥=11) → domain name for this layer's 命宮 rotation.
        let palaceNameByBranch: [Int: String]
        let label: String

        var byStarName: [String: SiHuaOverlayMark] {
            Dictionary(uniqueKeysWithValues: transforms.map { ($0.starNameZh, $0) })
        }
    }

    /// Bundle of natal + current transit layers for the chart UI.
    struct Bundle: Equatable, Sendable {
        let layers: [SiHuaOverlayLayer: LayerPayload]

        func payload(for layer: SiHuaOverlayLayer) -> LayerPayload? {
            layers[layer]
        }
    }

    // MARK: - Transforms

    /// Lookup 四化 for a heavenly stem (default 中州派; NS-48 school-aware).
    static func transforms(
        stemZh: String,
        layer: SiHuaOverlayLayer,
        school: String = "zhongzhou",
        customTable: [String: [String: String]]? = nil
    ) -> [SiHuaOverlayMark] {
        let table: [String: String]?
        switch school {
        case "sanhe":
            table = sanheByStem[stemZh]
        case "custom":
            if let custom = customTable?[stemZh] {
                // Custom tables use lu/quan/ke/ji keys — map to 化祿…
                var zh: [String: String] = [:]
                let map = [("lu", "化祿"), ("quan", "化權"), ("ke", "化科"), ("ji", "化忌")]
                for (en, label) in map {
                    if let star = custom[en] ?? custom[label] {
                        zh[label] = star
                    }
                }
                table = zh
            } else {
                table = zhongzhouByStem[stemZh]
            }
        default:
            table = zhongzhouByStem[stemZh]
        }
        guard let table else { return [] }
        return kindOrderZh.compactMap { kind in
            guard let star = table[kind] else { return nil }
            return SiHuaOverlayMark(layer: layer, kindZh: kind, starNameZh: star)
        }
    }

    /// Prefer API natal transforms when present; fall back to stem table.
    static func natalMarks(from ziwei: ZiWeiChartPayload, yearStemZh: String) -> [SiHuaOverlayMark] {
        if let api = ziwei.sihua?.transforms, !api.isEmpty {
            return api.compactMap { t in
                guard let kind = t.kindZh, let star = t.starNameZh else { return nil }
                return SiHuaOverlayMark(layer: .natal, kindZh: kind, starNameZh: star)
            }
        }
        return transforms(stemZh: yearStemZh, layer: .natal)
    }

    /// Marks for one star across all **enabled** layers (combine AC).
    static func marks(
        forStar starNameZh: String,
        enabled: Set<SiHuaOverlayLayer>,
        bundle: Bundle
    ) -> [SiHuaOverlayMark] {
        SiHuaOverlayLayer.allCases.compactMap { layer in
            guard enabled.contains(layer),
                  let mark = bundle.payload(for: layer)?.byStarName[starNameZh]
            else { return nil }
            return mark
        }
    }

    // MARK: - Palace rotation + 三易合一

    /// 逆布十二宮 from a transit / natal 命宮 earthly-branch cell.
    static func rotatePalaces(lifeBranchIndex: Int) -> [Int: String] {
        var map: [Int: String] = [:]
        for (domainIndex, name) in palaceNamesZh.enumerated() {
            let branch = (lifeBranchIndex - domainIndex + 12) % 12
            map[branch] = name
        }
        return map
    }

    /// 「三易合一」 label when 流年 overlay is on — 本命 / 大限 / 流年 names for one cell.
    static func sanYiHeYiLabel(
        branchIndex: Int,
        natalName: String,
        bundle: Bundle,
        liunianEnabled: Bool
    ) -> String? {
        guard liunianEnabled else { return nil }
        let daxian = bundle.payload(for: .daxian)?.palaceNameByBranch[branchIndex] ?? "—"
        let liunian = bundle.payload(for: .liunian)?.palaceNameByBranch[branchIndex] ?? "—"
        // Compact: 本命·命 / 大限·財 / 流年·官 (strip 宮 for density).
        return "本命·\(shortPalace(natalName)) / 大限·\(shortPalace(daxian)) / 流年·\(shortPalace(liunian))"
    }

    static func shortPalace(_ name: String) -> String {
        if name.hasSuffix("宮") {
            return String(name.dropLast())
        }
        return name
    }

    // MARK: - Free / premium gate

    /// Layers the user may enable given entitlement `sihua_overlays`.
    static func allowedLayers(isPremium: Bool) -> Set<SiHuaOverlayLayer> {
        if isPremium { return Set(SiHuaOverlayLayer.allCases) }
        return [.natal]
    }

    static func canEnable(_ layer: SiHuaOverlayLayer, isPremium: Bool) -> Bool {
        allowedLayers(isPremium: isPremium).contains(layer)
    }

    // MARK: - Build current overlay bundle

    /// Build natal + 大限 / 流年 / 流月 layers from chart + birth context.
    ///
    /// - Parameter selectedDaxianIndex: When set (NS-31 timeline tap), builds the
    ///   大限 overlay for that decade instead of only the age-current one.
    static func buildBundle(
        ziwei: ZiWeiChartPayload,
        yearStemZh: String,
        gender: String,
        birthYear: Int,
        reference: Date = Date(),
        selectedDaxianIndex: Int? = nil
    ) -> Bundle {
        guard let ming = ziwei.palaces.first(where: \.isLife) else {
            let natalOnly = LayerPayload(
                layer: .natal,
                stemZh: yearStemZh,
                transforms: natalMarks(from: ziwei, yearStemZh: yearStemZh),
                palaceNameByBranch: Dictionary(
                    uniqueKeysWithValues: ziwei.palaces.map { ($0.resolvedBranchIndex, $0.name) }
                ),
                label: yearStemZh
            )
            return Bundle(layers: [.natal: natalOnly])
        }

        let mingBranch = ming.resolvedBranchIndex
        let yearStemIndex = GanZhi.stemsZh.firstIndex(of: yearStemZh) ?? 0
        let bureauNumber = ziwei.wuxingJu?.number ?? 3
        let cal = Calendar(identifier: .gregorian)
        let refYear = cal.component(.year, from: reference)
        let refMonth = cal.component(.month, from: reference)
        let age = refYear - birthYear + 1 // 虛歲

        let natalMap = Dictionary(
            uniqueKeysWithValues: ziwei.palaces.map { ($0.resolvedBranchIndex, $0.name) }
        )
        var layers: [SiHuaOverlayLayer: LayerPayload] = [
            .natal: LayerPayload(
                layer: .natal,
                stemZh: yearStemZh,
                transforms: natalMarks(from: ziwei, yearStemZh: yearStemZh),
                palaceNameByBranch: natalMap,
                label: yearStemZh
            ),
        ]

        let daxianTimeline = DaxianEngine.timeline(
            mingGongBranchIndex: mingBranch,
            bureauNumber: bureauNumber,
            bureauNameZh: ziwei.wuxingJu?.nameZh,
            yearStemIndex: yearStemIndex,
            gender: gender,
            birthYear: birthYear,
            referenceAge: age
        )
        let selectedDecade: DaxianEngine.Decade? = {
            if let idx = selectedDaxianIndex {
                return daxianTimeline.decade(at: idx)
            }
            return daxianTimeline.currentDecade
        }()
        if let decade = selectedDecade {
            layers[.daxian] = DaxianEngine.overlayPayload(for: decade)
        }

        let yearPillar = GanZhi.fromSexagenaryIndex((refYear - 4) % 60)
        layers[.liunian] = LayerPayload(
            layer: .liunian,
            stemZh: yearPillar.stem,
            transforms: transforms(stemZh: yearPillar.stem, layer: .liunian),
            palaceNameByBranch: rotatePalaces(lifeBranchIndex: yearPillar.branchIndex),
            label: yearPillar.label
        )

        let monthPillar = monthGanZhi(year: refYear, month: refMonth)
        layers[.liuyue] = LayerPayload(
            layer: .liuyue,
            stemZh: monthPillar.stem,
            transforms: transforms(stemZh: monthPillar.stem, layer: .liuyue),
            palaceNameByBranch: rotatePalaces(lifeBranchIndex: monthPillar.branchIndex),
            label: monthPillar.label
        )

        return Bundle(layers: layers)
    }

    // MARK: - 大限 / 流月 helpers (NS-19 classical slice)

    struct DaxianDecade: Equatable, Sendable {
        let index: Int
        let startAge: Int
        let endAge: Int
        let lifeBranchIndex: Int
        let stemIndex: Int
    }

    /// 陽男陰女順行 · 陰男陽女逆行.
    static func daxianForward(gender: String, yearStemIndex: Int) -> Bool {
        let yang = yearStemIndex % 2 == 0
        let male = gender.lowercased().hasPrefix("m") || gender == "男"
        return (male && yang) || (!male && !yang)
    }

    /// 五虎遁: year stem → stem on a palace branch (寅-anchored).
    static func lifePalaceStemIndex(yearStemIndex: Int, palaceBranchIndex: Int) -> Int {
        let yinStem = BaZiCatalog.yearStemToYinMonthStem[yearStemIndex] ?? 2
        let yinBranch = 2 // 寅
        let offset = (palaceBranchIndex - yinBranch + 12) % 12
        return (yinStem + offset) % 10
    }

    static func currentDaxian(
        gender: String,
        yearStemIndex: Int,
        mingGongBranch: Int,
        bureauNumber: Int,
        birthYear: Int,
        age: Int
    ) -> DaxianDecade? {
        let forward = daxianForward(gender: gender, yearStemIndex: yearStemIndex)
        let step = forward ? 1 : -1
        let startAge = max(2, min(6, bureauNumber))
        for i in 0..<12 {
            let age0 = startAge + i * 10
            let age1 = age0 + 9
            guard age >= age0 && age <= age1 else { continue }
            let lifeBr = (mingGongBranch + step * i + 120) % 12
            let stem = lifePalaceStemIndex(yearStemIndex: yearStemIndex, palaceBranchIndex: lifeBr)
            return DaxianDecade(
                index: i,
                startAge: age0,
                endAge: age1,
                lifeBranchIndex: lifeBr,
                stemIndex: stem
            )
        }
        return nil
    }

    /// Approximate 節氣月柱 via 五虎遁 (寅=1 … 丑=12) for overlay UI.
    static func monthGanZhi(year: Int, month: Int) -> GanZhi {
        // Civil month → approximate 節氣 month index (立春≈2月 → 寅).
        // Feb→寅(0) … Jan→丑(11) — same ordering as DayunEngine monthly.
        let monthIndex: Int
        if month >= 2 {
            monthIndex = month - 2
        } else {
            monthIndex = 11
        }
        let yearForStem = month >= 2 ? year : year - 1
        let yearPillar = GanZhi.fromSexagenaryIndex((yearForStem - 4) % 60)
        let yinStem = BaZiCatalog.yearStemToYinMonthStem[yearPillar.stemIndex] ?? 2
        let stemIndex = (yinStem + monthIndex) % 10
        let branchIndex = (2 + monthIndex) % 12 // 寅起
        return GanZhi(stemIndex: stemIndex, branchIndex: branchIndex)
    }
}
