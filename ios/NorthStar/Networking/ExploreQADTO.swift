import Foundation

/// Request body for POST /ai/qa (NS-44 Explore conversational Q&A).
struct ExploreQARequestBody: Encodable, Sendable {
    let question: String
    let chartFacts: ExploreQAChartFacts
    let locale: String
    let conversationId: String?

    enum CodingKeys: String, CodingKey {
        case question
        case chartFacts = "chart_facts"
        case locale
        case conversationId = "conversation_id"
    }
}

struct ExploreQAChartFacts: Encodable, Equatable, Sendable {
    var dayMaster: String?
    var pillarsSummary: String?
    var shishen: String?
    var mingGongStars: String?
    var palaceFocus: String?
    var starFocus: String?
    var dualIdentity: String?

    enum CodingKeys: String, CodingKey {
        case dayMaster = "day_master"
        case pillarsSummary = "pillars_summary"
        case shishen
        case mingGongStars = "ming_gong_stars"
        case palaceFocus = "palace_focus"
        case starFocus = "star_focus"
        case dualIdentity = "dual_identity"
    }
}

struct ExploreQACitationDTO: Decodable, Equatable, Identifiable, Sendable {
    var id: String { "\(system)-\(label)-\(value)" }
    let system: String
    let label: String
    let value: String
}

struct ExploreQAQuotaDTO: Decodable, Equatable, Sendable {
    let isPremium: Bool
    let limit: Int?
    let used: Int
    let remaining: Int?
    let resetsOn: String

    enum CodingKeys: String, CodingKey {
        case isPremium = "is_premium"
        case limit, used, remaining
        case resetsOn = "resets_on"
    }

    var isExhausted: Bool {
        if isPremium { return false }
        return (remaining ?? 0) <= 0
    }
}

struct ExploreQAResponseDTO: Decodable, Equatable, Sendable {
    let answer: String
    let answerZh: String
    let answerEn: String
    let citations: [ExploreQACitationDTO]
    let systemsCited: [String]
    let ragChunkIds: [String]
    let safetyPassed: Bool
    let grounded: Bool
    let quota: ExploreQAQuotaDTO
    let promptExcerpt: String
    let conversationId: String?

    enum CodingKeys: String, CodingKey {
        case answer
        case answerZh = "answer_zh"
        case answerEn = "answer_en"
        case citations
        case systemsCited = "systems_cited"
        case ragChunkIds = "rag_chunk_ids"
        case safetyPassed = "safety_passed"
        case grounded
        case quota
        case promptExcerpt = "prompt_excerpt"
        case conversationId = "conversation_id"
    }
}
