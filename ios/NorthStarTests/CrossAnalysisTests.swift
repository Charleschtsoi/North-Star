import XCTest
@testable import NorthStar

/// NS-45 — 雙盤 cross-analysis AI reports.
final class CrossAnalysisTests: XCTestCase {
    func testThemeOrderMatchesSpec() {
        XCTAssertEqual(
            CrossAnalysisRequestBuilder.themeOrder,
            ["財運", "事業", "感情", "健康"]
        )
    }

    func testRequestBuilderUsesDualIdentity() {
        let identity = DualIdentitySummary(
            dayMaster: "壬水",
            mingGongStars: ["紫微", "天府"],
            summary: "壬水 · 紫微天府",
            hasMingGongStars: true,
            birthFingerprint: nil
        )
        let body = CrossAnalysisRequestBuilder.build(chart: nil, identity: identity)
        XCTAssertEqual(body.dayMaster, "壬水")
        XCTAssertEqual(body.mingGongStars, "紫微天府")
        XCTAssertEqual(body.dualIdentity, "壬水 · 紫微天府")
        XCTAssertEqual(body.locale, "zh-TW")
    }

    func testPremiumFeatureCrossAnalysisTitle() {
        XCTAssertEqual(PremiumFeature.crossAnalysis.rawValue, "cross_analysis")
        XCTAssertEqual(PremiumFeature.crossAnalysis.titleZh, "八字 × 紫微對讀")
        XCTAssertFalse(EntitlementDTO.freeFallback.allows("cross_analysis"))
        var premium = EntitlementDTO.freeFallback
        premium.isPremium = true
        XCTAssertTrue(premium.allows("cross_analysis"))
    }

    func testCrossAnalysisViewSourceHasDualColumnsAndPaywall() throws {
        let url = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/CrossAnalysisView.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(source.contains("財運"))
        XCTAssertTrue(source.contains("事業"))
        XCTAssertTrue(source.contains("感情"))
        XCTAssertTrue(source.contains("健康"))
        XCTAssertTrue(source.contains("八字"))
        XCTAssertTrue(source.contains("紫微"))
        XCTAssertTrue(source.contains("sharedHighlights") || source.contains("shared_highlights"))
        XCTAssertTrue(source.contains("diverged") || source.contains("視角分歧"))
        XCTAssertTrue(source.contains("SoftPaywallView"))
        XCTAssertTrue(source.contains("crossAnalysis") || source.contains("cross_analysis"))
    }

    func testChartHomeLinksToCrossAnalysis() throws {
        let url = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/ChartHomeView.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(source.contains("CrossAnalysisView") || source.contains("雙盤對讀"))
        XCTAssertTrue(source.contains("crossAnalysis") || source.contains("雙盤對讀"))
    }

    func testThemeDTODecodesSharedHighlights() throws {
        let json = """
        {
          "theme": "財運",
          "unified_zh": "雙盤同頻",
          "unified_en": "aligned",
          "diverged": false,
          "bazi_perspective_zh": "八字",
          "bazi_perspective_en": "BaZi",
          "ziwei_perspective_zh": "紫微",
          "ziwei_perspective_en": "ZiWei",
          "shared_highlights": ["日主壬水", "雙盤同頻 · 順勢"],
          "bazi_signal": "正財",
          "ziwei_signal": "武曲化祿",
          "bazi_polarity": "supportive",
          "ziwei_polarity": "supportive"
        }
        """.data(using: .utf8)!
        let theme = try JSONDecoder().decode(CrossAnalysisThemeDTO.self, from: json)
        XCTAssertEqual(theme.theme, "財運")
        XCTAssertFalse(theme.diverged)
        XCTAssertEqual(theme.sharedHighlights.count, 2)
        XCTAssertTrue(theme.sharedHighlights.contains("日主壬水"))
    }
}
