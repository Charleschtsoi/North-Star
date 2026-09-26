import XCTest
@testable import NorthStar

/// NS-47 — Explore 命理學堂 glossary.
final class GlossaryAcademyTests: XCTestCase {
    private var repoRoot: URL {
        URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    func testExploreHomeHostsAcademyCTA() throws {
        let url = repoRoot.appendingPathComponent("NorthStar/Views/ExploreHomeView.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(source.contains("命理學堂"))
        XCTAssertTrue(source.contains("GlossaryAcademyView"))
        XCTAssertFalse(source.contains("命理學堂詞彙稍後補上"))
    }

    func testAcademyViewListsRequiredCategories() throws {
        let url = repoRoot.appendingPathComponent("NorthStar/Views/GlossaryAcademyView.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(source.contains("八字基礎"))
        XCTAssertTrue(source.contains("紫微基礎"))
        XCTAssertTrue(source.contains("bazi_vs_ziwei") || source.contains("八字 vs 紫微"))
        XCTAssertTrue(source.contains("GlossaryLearnMoreLink"))
    }

    func testInterpretationCardLinksGlossary() throws {
        let url = repoRoot.appendingPathComponent("NorthStar/Views/InterpretationCardLoader.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(source.contains("GlossaryLearnMoreLink"))
        XCTAssertTrue(source.contains("命理學堂"))
    }

    func testShenShaSheetLinksGlossary() throws {
        let url = repoRoot.appendingPathComponent("NorthStar/Views/ShenShaSection.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(source.contains("GlossaryLearnMoreLink"))
        XCTAssertTrue(source.contains("命理學堂"))
    }

    func testLocalKeyMapsStarsAndPalaces() {
        XCTAssertEqual(
            GlossaryLearnMoreLink.localKey(for: "紫微", system: "ziwei"),
            "ziwei.star.紫微"
        )
        XCTAssertEqual(
            GlossaryLearnMoreLink.localKey(for: "命宮", system: "ziwei"),
            "ziwei.palace.命宮"
        )
        XCTAssertEqual(
            GlossaryLearnMoreLink.localKey(for: "正財", system: "bazi"),
            "bazi.shishen"
        )
    }

    func testPlainBodyStripsMarkdownNoise() {
        let md = """
        # 天干地支

        **天干**像天氣。

        | a | b |
        | --- | --- |
        | 1 | 2 |
        """
        let plain = GlossaryEntryView.plainBody(from: md)
        XCTAssertTrue(plain.contains("天干地支"))
        XCTAssertTrue(plain.contains("天干像天氣") || plain.contains("天干"))
        XCTAssertFalse(plain.contains("**"))
        XCTAssertFalse(plain.hasPrefix("#"))
    }

    func testFallbackCatalogCoversEightSections() {
        let catalog = GlossaryService.localFallbackCatalog
        XCTAssertEqual(catalog.categories.count, 8)
        XCTAssertTrue(catalog.editableWithoutRelease)
        XCTAssertEqual(catalog.guides.first?.id, "bazi_vs_ziwei")
        let ids = Set(catalog.categories.map(\.id))
        for needed in [
            "ganzhi", "shishen", "wuxing", "shensha",
            "fourteen_stars", "twelve_palaces", "sihua", "aux_stars",
        ] {
            XCTAssertTrue(ids.contains(needed), needed)
        }
    }

    func testDTOCodingKeysMatchAPI() throws {
        let json = """
        {
          "version": 1,
          "editable_without_release": true,
          "categories": [{
            "id": "ganzhi",
            "title_zh": "天干地支",
            "title_en": "Stems",
            "system": "bazi",
            "summary_zh": "座標",
            "summary_en": "coords",
            "entry_key": "bazi.ganzhi"
          }],
          "guides": [{
            "id": "bazi_vs_ziwei",
            "title_zh": "八字 vs 紫微",
            "title_en": "Compare",
            "summary_zh": "並讀",
            "summary_en": "together",
            "entry_key": "guide.bazi_vs_ziwei"
          }],
          "entry_count": 9
        }
        """
        let data = Data(json.utf8)
        let decoded = try JSONDecoder().decode(GlossaryCatalogDTO.self, from: data)
        XCTAssertEqual(decoded.categories.first?.titleZh, "天干地支")
        XCTAssertTrue(decoded.editableWithoutRelease)
        XCTAssertEqual(decoded.guides.first?.entryKey, "guide.bazi_vs_ziwei")
    }
}
