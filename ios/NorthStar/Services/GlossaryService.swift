import Foundation

/// Fetches 命理學堂 glossary content from the Markdown CMS API (NS-47).
@MainActor
final class GlossaryService: ObservableObject {
    private var client: APIClient
    private var catalogCache: GlossaryCatalogDTO?
    private var entryCache: [String: GlossaryEntryDTO] = [:]

    init(client: APIClient) {
        self.client = client
    }

    func configure(client: APIClient) {
        self.client = client
    }

    func catalog(force: Bool = false) async throws -> GlossaryCatalogDTO {
        if !force, let catalogCache { return catalogCache }
        let loaded = try await client.fetchGlossaryCatalog()
        catalogCache = loaded
        return loaded
    }

    func entry(key: String) async throws -> GlossaryEntryDTO {
        if let cached = entryCache[key] { return cached }
        let loaded = try await client.fetchGlossaryEntry(key: key)
        entryCache[key] = loaded
        return loaded
    }

    /// Resolve a chart-tap term into a glossary entry key.
    func resolve(term: String, system: String?) async throws -> GlossaryResolveDTO {
        try await client.resolveGlossaryTerm(term: term, system: system)
    }

    /// Offline fallback catalog when API is unreachable (still Traditional Chinese).
    static var localFallbackCatalog: GlossaryCatalogDTO {
        GlossaryCatalogDTO(
            version: 1,
            editableWithoutRelease: true,
            categories: [
                .init(id: "ganzhi", titleZh: "天干地支", titleEn: "Stems", system: "bazi",
                      summaryZh: "十天干與十二地支，組成八字四柱的時間座標。",
                      summaryEn: "Stems & branches", entryKey: "bazi.ganzhi"),
                .init(id: "shishen", titleZh: "十神", titleEn: "Ten Gods", system: "bazi",
                      summaryZh: "以日主為中心的十種關係角色。",
                      summaryEn: "Ten Gods", entryKey: "bazi.shishen"),
                .init(id: "wuxing", titleZh: "五行", titleEn: "Elements", system: "bazi",
                      summaryZh: "木火土金水的生剋與平衡。",
                      summaryEn: "Five Elements", entryKey: "bazi.wuxing"),
                .init(id: "shensha", titleZh: "神煞", titleEn: "Shen Sha", system: "bazi",
                      summaryZh: "稀疏的傾向標籤，不是判決。",
                      summaryEn: "Shen Sha", entryKey: "bazi.shensha"),
                .init(id: "fourteen_stars", titleZh: "十四主星", titleEn: "Stars", system: "ziwei",
                      summaryZh: "紫微系與天府系十四顆主星。",
                      summaryEn: "Fourteen stars", entryKey: "ziwei.fourteen_stars"),
                .init(id: "twelve_palaces", titleZh: "十二宮", titleEn: "Palaces", system: "ziwei",
                      summaryZh: "十二個人生領域的空間座標。",
                      summaryEn: "Twelve palaces", entryKey: "ziwei.twelve_palaces"),
                .init(id: "sihua", titleZh: "四化", titleEn: "Sihua", system: "ziwei",
                      summaryZh: "祿權科忌四種飛星動能。",
                      summaryEn: "Four transformations", entryKey: "ziwei.sihua"),
                .init(id: "aux_stars", titleZh: "輔煞", titleEn: "Aux", system: "ziwei",
                      summaryZh: "輔星添助力，煞星添張力。",
                      summaryEn: "Auxiliary stars", entryKey: "ziwei.aux_stars"),
            ],
            guides: [
                .init(
                    id: "bazi_vs_ziwei",
                    titleZh: "八字 vs 紫微",
                    titleEn: "BaZi vs Zi Wei",
                    summaryZh: "時間座標與空間座標如何並讀。",
                    summaryEn: "Read time and space together.",
                    entryKey: "guide.bazi_vs_ziwei"
                ),
            ],
            entryCount: 9
        )
    }
}
