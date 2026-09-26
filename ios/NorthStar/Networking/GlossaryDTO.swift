import Foundation

/// Catalog category for Explore 命理學堂 (NS-47).
struct GlossaryCategoryDTO: Decodable, Equatable, Identifiable, Sendable {
    let id: String
    let titleZh: String
    let titleEn: String
    let system: String
    let summaryZh: String
    let summaryEn: String
    let entryKey: String

    enum CodingKeys: String, CodingKey {
        case id
        case titleZh = "title_zh"
        case titleEn = "title_en"
        case system
        case summaryZh = "summary_zh"
        case summaryEn = "summary_en"
        case entryKey = "entry_key"
    }
}

/// 八字 vs 紫微 comparison guide card.
struct GlossaryGuideDTO: Decodable, Equatable, Identifiable, Sendable {
    let id: String
    let titleZh: String
    let titleEn: String
    let summaryZh: String
    let summaryEn: String
    let entryKey: String

    enum CodingKeys: String, CodingKey {
        case id
        case titleZh = "title_zh"
        case titleEn = "title_en"
        case summaryZh = "summary_zh"
        case summaryEn = "summary_en"
        case entryKey = "entry_key"
    }
}

/// Full Markdown entry from backend CMS.
struct GlossaryEntryDTO: Decodable, Equatable, Sendable {
    let key: String
    let titleZh: String
    let bodyMd: String
    let system: String
    let categoryId: String?
    let source: String

    enum CodingKeys: String, CodingKey {
        case key
        case titleZh = "title_zh"
        case bodyMd = "body_md"
        case system
        case categoryId = "category_id"
        case source
    }
}

struct GlossaryCatalogDTO: Decodable, Equatable, Sendable {
    let version: Int
    let editableWithoutRelease: Bool
    let categories: [GlossaryCategoryDTO]
    let guides: [GlossaryGuideDTO]
    let entryCount: Int

    enum CodingKeys: String, CodingKey {
        case version
        case editableWithoutRelease = "editable_without_release"
        case categories
        case guides
        case entryCount = "entry_count"
    }
}

struct GlossaryResolveDTO: Decodable, Equatable, Sendable {
    let term: String
    let entryKey: String?
    let found: Bool
    let systemHint: String?

    enum CodingKeys: String, CodingKey {
        case term
        case entryKey = "entry_key"
        case found
        case systemHint = "system_hint"
    }
}
