import Foundation

/// Request body for POST /ai/interpret (NS-38).
struct InterpretationRequestBody: Encodable, Sendable {
    let target: String
    let starNameZh: String?
    let palaceNameZh: String
    let palaceBranchZh: String
    let brightnessZh: String?
    let sihuaKindZh: String?
    let starsSummary: String?
    let locale: String

    enum CodingKeys: String, CodingKey {
        case target
        case starNameZh = "star_name_zh"
        case palaceNameZh = "palace_name_zh"
        case palaceBranchZh = "palace_branch_zh"
        case brightnessZh = "brightness_zh"
        case sihuaKindZh = "sihua_kind_zh"
        case starsSummary = "stars_summary"
        case locale
    }
}

/// AI interpretation card response (NS-38) — bilingual-ready.
struct InterpretationResponseDTO: Decodable, Equatable, Sendable {
    let target: String
    let text: String
    let textZh: String
    let textEn: String
    let cached: Bool
    let safetyPassed: Bool
    let promptExcerpt: String

    enum CodingKeys: String, CodingKey {
        case target, text, cached
        case textZh = "text_zh"
        case textEn = "text_en"
        case safetyPassed = "safety_passed"
        case promptExcerpt = "prompt_excerpt"
    }
}
