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

    enum CodingKeys: String, CodingKey {
        case mingGongStars = "ming_gong_stars"
        case palaces
        case wuxingJu = "wuxing_ju"
        case sihua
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
    let isLife: Bool
    let isBody: Bool
    let stars: [PalaceStar]

    enum CodingKeys: String, CodingKey {
        case index, name, branch, stars
        case isLife = "is_life"
        case isBody = "is_body"
    }
}

struct PalaceStar: Codable, Equatable, Sendable, Identifiable {
    var id: String { "\(nameZh)-\(className ?? "")" }
    let nameZh: String
    let className: String?
    let sihua: PalaceStarSiHua?

    enum CodingKeys: String, CodingKey {
        case nameZh = "name_zh"
        case className = "class"
        case sihua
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
    let displayName: String?

    enum CodingKeys: String, CodingKey {
        case calendar, year, month, day, hour, minute, gender, latitude, longitude
        case timezoneName = "timezone_name"
        case isLeap = "is_leap"
        case sihuaSchool = "sihua_school"
        case displayName = "display_name"
    }
}
