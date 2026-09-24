import Foundation

/// Request / response DTOs for POST /ai/cross-analysis (NS-45).
struct CrossAnalysisRequestBody: Encodable, Sendable {
    var dayMaster: String?
    var pillarsSummary: String?
    var shishenSummary: String?
    var dayMasterStrength: String?
    var wuxingBalance: String?
    var mingGongStars: String?
    var caiBo: String?
    var guanLu: String?
    var fuQi: String?
    var jiE: String?
    var dualIdentity: String?
    var themes: [CrossAnalysisThemeSignalBody]?
    var locale: String

    enum CodingKeys: String, CodingKey {
        case dayMaster = "day_master"
        case pillarsSummary = "pillars_summary"
        case shishenSummary = "shishen_summary"
        case dayMasterStrength = "day_master_strength"
        case wuxingBalance = "wuxing_balance"
        case mingGongStars = "ming_gong_stars"
        case caiBo = "cai_bo"
        case guanLu = "guan_lu"
        case fuQi = "fu_qi"
        case jiE = "ji_e"
        case dualIdentity = "dual_identity"
        case themes
        case locale
    }
}

struct CrossAnalysisThemeSignalBody: Encodable, Sendable {
    var theme: String
    var baziSignal: String
    var ziweiSignal: String
    var baziPolarity: String?
    var ziweiPolarity: String?

    enum CodingKeys: String, CodingKey {
        case theme
        case baziSignal = "bazi_signal"
        case ziweiSignal = "ziwei_signal"
        case baziPolarity = "bazi_polarity"
        case ziweiPolarity = "ziwei_polarity"
    }
}

struct CrossAnalysisThemeDTO: Decodable, Equatable, Identifiable, Sendable {
    var id: String { theme }
    let theme: String
    let unifiedZh: String
    let unifiedEn: String
    let diverged: Bool
    let baziPerspectiveZh: String
    let baziPerspectiveEn: String
    let ziweiPerspectiveZh: String
    let ziweiPerspectiveEn: String
    let sharedHighlights: [String]
    let baziSignal: String
    let ziweiSignal: String
    let baziPolarity: String
    let ziweiPolarity: String

    enum CodingKeys: String, CodingKey {
        case theme
        case unifiedZh = "unified_zh"
        case unifiedEn = "unified_en"
        case diverged
        case baziPerspectiveZh = "bazi_perspective_zh"
        case baziPerspectiveEn = "bazi_perspective_en"
        case ziweiPerspectiveZh = "ziwei_perspective_zh"
        case ziweiPerspectiveEn = "ziwei_perspective_en"
        case sharedHighlights = "shared_highlights"
        case baziSignal = "bazi_signal"
        case ziweiSignal = "ziwei_signal"
        case baziPolarity = "bazi_polarity"
        case ziweiPolarity = "ziwei_polarity"
    }

    func unified(localeIsEnglish: Bool) -> String {
        localeIsEnglish ? unifiedEn : unifiedZh
    }

    func baziPerspective(localeIsEnglish: Bool) -> String {
        localeIsEnglish ? baziPerspectiveEn : baziPerspectiveZh
    }

    func ziweiPerspective(localeIsEnglish: Bool) -> String {
        localeIsEnglish ? ziweiPerspectiveEn : ziweiPerspectiveZh
    }
}

struct CrossAnalysisResponseDTO: Decodable, Equatable, Sendable {
    let dualIdentity: String
    let summary: String
    let themes: [CrossAnalysisThemeDTO]
    let sharedThemeLabels: [String]
    let divergedThemes: [String]
    let systemsCited: [String]
    let ragChunkIds: [String]
    let safetyPassed: Bool
    let grounded: Bool
    let promptExcerpt: String

    enum CodingKeys: String, CodingKey {
        case dualIdentity = "dual_identity"
        case summary
        case themes
        case sharedThemeLabels = "shared_theme_labels"
        case divergedThemes = "diverged_themes"
        case systemsCited = "systems_cited"
        case ragChunkIds = "rag_chunk_ids"
        case safetyPassed = "safety_passed"
        case grounded
        case promptExcerpt = "prompt_excerpt"
    }
}

/// Builds a cross-analysis request from the live dual chart (NS-45).
enum CrossAnalysisRequestBuilder {
    static let themeOrder = ["財運", "事業", "感情", "健康"]

    static func build(
        chart: DualChartResponse?,
        identity: DualIdentitySummary?,
        locale: String = "zh-TW"
    ) -> CrossAnalysisRequestBody {
        let bazi = chart?.bazi
        let ziwei = chart?.ziwei
        let pillars = bazi.map {
            "\($0.labels.year) \($0.labels.month) \($0.labels.day) \($0.labels.hour)"
        }
        let shishen = bazi?.tenGods?.byStem?.values.compactMap(\.nameZh).joined(separator: "、")
        let strength = bazi?.elementStrength?.strengthLabelZh
        let wuxing: String? = {
            guard let ratios = bazi?.elementStrength?.fiveElements?.ratiosZh else { return nil }
            let parts = ratios.sorted { $0.key < $1.key }.map { "\($0.key)\(Int($0.value * 100))%" }
            return parts.isEmpty ? nil : parts.joined(separator: " ")
        }()

        func palaceSummary(_ name: String) -> String? {
            guard let palace = ziwei?.palaces.first(where: { $0.name.contains(name) }) else {
                return nil
            }
            let starParts: [String] = palace.stars.map { star in
                if let kind = star.sihua?.kindZh, !kind.isEmpty {
                    return "\(star.nameZh)\(kind)"
                }
                return star.nameZh
            }
            let stars = starParts.joined()
            return stars.isEmpty ? palace.name : "\(palace.name)：\(stars)"
        }

        return CrossAnalysisRequestBody(
            dayMaster: identity?.dayMaster ?? chart?.identity.dayMaster ?? bazi?.dayMaster.labelZh,
            pillarsSummary: pillars,
            shishenSummary: shishen,
            dayMasterStrength: strength,
            wuxingBalance: wuxing,
            mingGongStars: identity?.mingGongStars.joined()
                ?? chart?.identity.mingGongStars.joined()
                ?? ziwei?.mingGongStars.joined(),
            caiBo: palaceSummary("財帛"),
            guanLu: palaceSummary("官祿") ?? palaceSummary("事業"),
            fuQi: palaceSummary("夫妻"),
            jiE: palaceSummary("疾厄"),
            dualIdentity: identity?.summary ?? chart?.identity.summary,
            themes: nil,
            locale: locale
        )
    }
}
