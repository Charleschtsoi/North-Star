import Foundation

/// Request body for POST /ai/chart-qa (NS-120 finite 「問問你的盤」).
struct ChartQARequestBody: Encodable, Sendable {
    let question: String
    let chartFacts: ChartQAFactsDTO
    let locale: String
    let entryId: String
    let entryKind: String
    let turnIndex: Int
    let contextKey: String?
    let preferOffline: Bool

    enum CodingKeys: String, CodingKey {
        case question
        case chartFacts = "chart_facts"
        case locale
        case entryId = "entry_id"
        case entryKind = "entry_kind"
        case turnIndex = "turn_index"
        case contextKey = "context_key"
        case preferOffline = "prefer_offline"
    }
}

/// Natal facts the server must cite.
struct ChartQAFactsDTO: Encodable, Equatable, Sendable {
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

    var hasGrounding: Bool {
        let values = [dayMaster, pillarsSummary, mingGongStars, palaceFocus, starFocus, dualIdentity]
        return values.contains { ($0 ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false }
    }
}

struct ChartQACitationDTO: Decodable, Equatable, Identifiable, Sendable {
    let system: String
    let label: String
    let value: String

    var id: String { "\(system)|\(label)|\(value)" }
}

struct ChartQAQuotaDTO: Decodable, Equatable, Sendable {
    let isPremium: Bool
    let limit: Int
    let used: Int
    let remaining: Int
    let resetsOn: String

    enum CodingKeys: String, CodingKey {
        case isPremium = "is_premium"
        case limit
        case used
        case remaining
        case resetsOn = "resets_on"
    }

    var isExhausted: Bool { remaining <= 0 }
}

struct ChartQAResponseDTO: Decodable, Equatable, Sendable {
    let answer: String
    let answerZh: String
    let answerEn: String
    let citations: [ChartQACitationDTO]
    let systemsCited: [String]
    let grounded: Bool
    let safetyPassed: Bool
    let offline: Bool
    let sessionDone: Bool
    let turnsRemaining: Int
    let closeMessageZh: String?
    let closeMessageEn: String?
    let exploreLessonHint: String?
    let topic: String
    let wordCount: Int
    let quota: ChartQAQuotaDTO
    let entryId: String
    let turnIndex: Int

    enum CodingKeys: String, CodingKey {
        case answer
        case answerZh = "answer_zh"
        case answerEn = "answer_en"
        case citations
        case systemsCited = "systems_cited"
        case grounded
        case safetyPassed = "safety_passed"
        case offline
        case sessionDone = "session_done"
        case turnsRemaining = "turns_remaining"
        case closeMessageZh = "close_message_zh"
        case closeMessageEn = "close_message_en"
        case exploreLessonHint = "explore_lesson_hint"
        case topic
        case wordCount = "word_count"
        case quota
        case entryId = "entry_id"
        case turnIndex = "turn_index"
    }
}
