import Foundation

struct DualChartResponse: Codable, Equatable, Sendable {
    let version: Int
    let schema: String
    let identity: ChartIdentity
    let bazi: BaziChartPayload
    let ziwei: ZiWeiChartPayload
}

struct ChartIdentity: Codable, Equatable, Sendable {
    let dayMaster: String
    let mingGongStars: [String]
    let summary: String
    let genderZh: String?
    let wuxingJu: String?

    enum CodingKeys: String, CodingKey {
        case dayMaster = "day_master"
        case mingGongStars = "ming_gong_stars"
        case summary
        case genderZh = "gender_zh"
        case wuxingJu = "wuxing_ju"
    }
}

struct BaziChartPayload: Codable, Equatable, Sendable {
    let labels: PillarLabels
    let dayMaster: DayMasterInfo
    let tenGods: TenGodsPayload?
    let elementStrength: ElementStrengthPayload?
    let birth: BirthMeta?

    enum CodingKeys: String, CodingKey {
        case labels
        case dayMaster = "day_master"
        case tenGods = "ten_gods"
        case elementStrength = "element_strength"
        case birth
    }
}

struct PillarLabels: Codable, Equatable, Sendable {
    let year: String
    let month: String
    let day: String
    let hour: String
}

struct DayMasterInfo: Codable, Equatable, Sendable {
    let stem: String
    let elementZh: String
    let labelZh: String

    enum CodingKeys: String, CodingKey {
        case stem
        case elementZh = "element_zh"
        case labelZh = "label_zh"
    }
}

struct TenGodsPayload: Codable, Equatable, Sendable {
    let dayMaster: String?
    let byStem: [String: StemGod]?

    enum CodingKeys: String, CodingKey {
        case dayMaster = "day_master"
        case byStem = "by_stem"
    }
}

struct StemGod: Codable, Equatable, Sendable {
    let stem: String?
    let nameZh: String?

    enum CodingKeys: String, CodingKey {
        case stem
        case nameZh = "name_zh"
    }
}

struct ElementStrengthPayload: Codable, Equatable, Sendable {
    let fiveElements: FiveElementsBlock?
    let dayMasterStrength: DayMasterStrengthBlock?

    enum CodingKeys: String, CodingKey {
        case fiveElements = "five_elements"
        case dayMasterStrength = "day_master_strength"
    }

    var strengthLabelZh: String? {
        dayMasterStrength?.labelZh
    }
}

struct FiveElementsBlock: Codable, Equatable, Sendable {
    let ratiosZh: [String: Double]?

    enum CodingKeys: String, CodingKey {
        case ratiosZh = "ratios_zh"
    }
}

struct DayMasterStrengthBlock: Codable, Equatable, Sendable {
    let labelZh: String?

    enum CodingKeys: String, CodingKey {
        case labelZh = "label_zh"
    }
}

struct BirthMeta: Codable, Equatable, Sendable {
    let lunar: LunarMeta?
}

struct LunarMeta: Codable, Equatable, Sendable {
    let labelZh: String?

    enum CodingKeys: String, CodingKey {
        case labelZh = "label_zh"
    }
}

struct ZiWeiChartPayload: Codable, Equatable, Sendable {
    let mingGongStars: [String]
    let palaces: [PalacePayload]
    let wuxingJu: WuXingJuPayload?
    let sihua: SiHuaPayload?
    let brightness: BrightnessPayload?
    /// 宮干四化 overlay (NS-49) — optional for older payloads.
    let palaceSihua: PalaceSiHuaPayload?

    enum CodingKeys: String, CodingKey {
        case mingGongStars = "ming_gong_stars"
        case palaces
        case wuxingJu = "wuxing_ju"
        case sihua
        case brightness
        case palaceSihua = "palace_sihua"
    }

    init(
        mingGongStars: [String],
        palaces: [PalacePayload],
        wuxingJu: WuXingJuPayload? = nil,
        sihua: SiHuaPayload? = nil,
        brightness: BrightnessPayload? = nil,
        palaceSihua: PalaceSiHuaPayload? = nil
    ) {
        self.mingGongStars = mingGongStars
        self.palaces = palaces
        self.wuxingJu = wuxingJu
        self.sihua = sihua
        self.brightness = brightness
        self.palaceSihua = palaceSihua
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mingGongStars = try c.decodeIfPresent([String].self, forKey: .mingGongStars) ?? []
        palaces = try c.decodeIfPresent([PalacePayload].self, forKey: .palaces) ?? []
        wuxingJu = try c.decodeIfPresent(WuXingJuPayload.self, forKey: .wuxingJu)
        sihua = try c.decodeIfPresent(SiHuaPayload.self, forKey: .sihua)
        brightness = try c.decodeIfPresent(BrightnessPayload.self, forKey: .brightness)
        palaceSihua = try c.decodeIfPresent(PalaceSiHuaPayload.self, forKey: .palaceSihua)
    }
}

/// API ``palace_sihua`` payload (NS-49).
struct PalaceSiHuaPayload: Codable, Equatable, Sendable {
    let school: String?
    let yearStem: String?
    let palaces: [PalaceSiHuaSlotPayload]

    enum CodingKeys: String, CodingKey {
        case school
        case yearStem = "year_stem"
        case palaces
    }
}

struct PalaceSiHuaSlotPayload: Codable, Equatable, Sendable {
    let branchIndex: Int
    let stemZh: String
    let oppositeBranchIndex: Int
    let oppositeStemZh: String
    let selfHits: [PalaceSiHuaHitPayload]?
    let inwardHits: [PalaceSiHuaHitPayload]?

    enum CodingKeys: String, CodingKey {
        case branchIndex = "branch_index"
        case stemZh = "stem_zh"
        case oppositeBranchIndex = "opposite_branch_index"
        case oppositeStemZh = "opposite_stem_zh"
        case selfHits = "self"
        case inwardHits = "inward"
    }
}

struct PalaceSiHuaHitPayload: Codable, Equatable, Sendable {
    let kindZh: String?
    let starNameZh: String?
    let type: String?
    let typeZh: String?
    let sourceStemZh: String?
    let sourceBranchIndex: Int?

    enum CodingKeys: String, CodingKey {
        case kindZh = "kind_zh"
        case starNameZh = "star_name_zh"
        case type
        case typeZh = "type_zh"
        case sourceStemZh = "source_stem_zh"
        case sourceBranchIndex = "source_branch_index"
    }
}

struct BrightnessPayload: Codable, Equatable, Sendable {
    let tableVersion: Int?
    let byStarId: [String: BrightnessLevelPayload]?

    enum CodingKeys: String, CodingKey {
        case tableVersion = "table_version"
        case byStarId = "by_star_id"
    }
}

struct BrightnessLevelPayload: Codable, Equatable, Sendable {
    let level: String?
    let levelZh: String?
    let rank: Int?
    let branch: String?
    let branchIndex: Int?

    enum CodingKeys: String, CodingKey {
        case level
        case levelZh = "level_zh"
        case rank
        case branch
        case branchIndex = "branch_index"
    }
}

struct WuXingJuPayload: Codable, Equatable, Sendable {
    let nameZh: String?
    let number: Int?

    enum CodingKeys: String, CodingKey {
        case nameZh = "name_zh"
        case number
    }
}

struct SiHuaPayload: Codable, Equatable, Sendable {
    let schoolZh: String?
    let transforms: [SiHuaTransformPayload]?

    enum CodingKeys: String, CodingKey {
        case schoolZh = "school_zh"
        case transforms
    }
}

struct SiHuaTransformPayload: Codable, Equatable, Sendable {
    let kindZh: String?
    let starNameZh: String?

    enum CodingKeys: String, CodingKey {
        case kindZh = "kind_zh"
        case starNameZh = "star_name_zh"
    }
}

struct PalacePayload: Codable, Equatable, Sendable, Identifiable {
    var id: Int { index }
    let index: Int
    let name: String
    let branch: String
    let branchIndex: Int?
    let isLife: Bool
    let isBody: Bool
    let stars: [PalaceStar]

    enum CodingKeys: String, CodingKey {
        case index, name, branch, stars
        case branchIndex = "branch_index"
        case isLife = "is_life"
        case isBody = "is_body"
    }

    /// Resolved 地支 index (子=0…亥=11) for traditional grid placement.
    var resolvedBranchIndex: Int {
        if let branchIndex { return branchIndex }
        return ZiWeiGridLayout.branchIndex(for: branch) ?? index
    }
}

struct PalaceStar: Codable, Equatable, Sendable, Identifiable {
    var id: String { "\(nameZh)-\(className ?? "")" }
    let nameZh: String
    let className: String?
    let sihua: PalaceStarSiHua?
    let brightness: StarBrightnessPayload?

    enum CodingKeys: String, CodingKey {
        case nameZh = "name_zh"
        case className = "class"
        case sihua
        case brightness
    }

    var isMajor: Bool { className == "major" || StarBrightness.majorStarsZh.contains(nameZh) }
    var isAuxiliary: Bool { className == "auxiliary" || StarBrightness.auxiliaryStarsZh.contains(nameZh) }
    var isMalefic: Bool { className == "malefic" || StarBrightness.maleficStarsZh.contains(nameZh) }

    /// Brightness 廟/旺/…/陷 — API first, then classical table for majors.
    func resolvedBrightnessZh(branch: String) -> String? {
        if let level = brightness?.levelZh, !level.isEmpty { return level }
        return StarBrightness.lookup(starNameZh: nameZh, branchZh: branch)
    }
}

struct StarBrightnessPayload: Codable, Equatable, Sendable {
    let level: String?
    let levelZh: String?
    let rank: Int?
    let tableVersion: Int?

    enum CodingKeys: String, CodingKey {
        case level
        case levelZh = "level_zh"
        case rank
        case tableVersion = "table_version"
    }
}

struct PalaceStarSiHua: Codable, Equatable, Sendable {
    let kindZh: String?

    enum CodingKeys: String, CodingKey {
        case kindZh = "kind_zh"
    }
}

struct ChartGenerateRequest: Encodable, Sendable {
    let calendar: String
    let year: Int
    let month: Int
    let day: Int
    let hour: Int
    let minute: Int
    let gender: String
    let latitude: Double
    let longitude: Double
    let timezoneName: String
    let isLeap: Bool
    let sihuaSchool: String
    /// Stem (甲…癸) → {lu,quan,ke,ji} when ``sihuaSchool == "custom"`` (NS-48).
    let sihuaCustomTable: [String: [String: String]]?
    let displayName: String?

    enum CodingKeys: String, CodingKey {
        case calendar, year, month, day, hour, minute, gender, latitude, longitude
        case timezoneName = "timezone_name"
        case isLeap = "is_leap"
        case sihuaSchool = "sihua_school"
        case sihuaCustomTable = "sihua_custom_table"
        case displayName = "display_name"
    }

    init(
        calendar: String,
        year: Int,
        month: Int,
        day: Int,
        hour: Int,
        minute: Int,
        gender: String,
        latitude: Double,
        longitude: Double,
        timezoneName: String,
        isLeap: Bool,
        sihuaSchool: String = "zhongzhou",
        sihuaCustomTable: [String: [String: String]]? = nil,
        displayName: String? = nil
    ) {
        self.calendar = calendar
        self.year = year
        self.month = month
        self.day = day
        self.hour = hour
        self.minute = minute
        self.gender = gender
        self.latitude = latitude
        self.longitude = longitude
        self.timezoneName = timezoneName
        self.isLeap = isLeap
        self.sihuaSchool = sihuaSchool
        self.sihuaCustomTable = sihuaCustomTable
        self.displayName = displayName
    }
}
