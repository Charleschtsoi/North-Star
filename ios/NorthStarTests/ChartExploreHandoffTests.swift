import XCTest
@testable import NorthStar

/// NS-69 — Explore ↔ 命盤 contextual learn / see-on-chart handoff.
@MainActor
final class ChartExploreHandoffTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var store: ChartExploreHandoffStore!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        store = ChartExploreHandoffStore()
    }

    override func tearDown() async throws {
        store.reset()
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
        store = nil
    }

    // MARK: - Catalog / glossary_key routing

    func testCatalogIncludesTopKeysAnd日主命宮主星四化() {
        XCTAssertNotNil(ChartExploreCatalog.term(forKey: "bazi.day_master"))
        XCTAssertNotNil(ChartExploreCatalog.term(forKey: "ziwei.palace.命宮"))
        XCTAssertNotNil(ChartExploreCatalog.term(forKey: "ziwei.star.紫微"))
        XCTAssertNotNil(ChartExploreCatalog.term(forKey: "ziwei.sihua"))
        XCTAssertGreaterThanOrEqual(ChartExploreCatalog.terms.count, 20)
        XCTAssertEqual(ChartExploreCatalog.learnCTAZh, "了解這個概念")
        XCTAssertEqual(ChartExploreCatalog.returnCTAZh, "回到我的盤")
    }

    func testResolveStableGlossaryKey() {
        let star = ChartExploreCatalog.resolve(displayTerm: "紫微", systemHint: "ziwei")
        XCTAssertEqual(star?.glossaryKey, "ziwei.star.紫微")
        XCTAssertEqual(star?.highlight.kind, .star)

        let dayMaster = ChartExploreCatalog.resolve(displayTerm: "日主", systemHint: "bazi")
        XCTAssertEqual(dayMaster?.glossaryKey, "bazi.day_master")
    }

    func testMissingContentStubCopyIsCalm() {
        XCTAssertTrue(ChartExploreCatalog.missingStubZh.contains("尚在整理")
            || ChartExploreCatalog.missingStubZh.contains("回你的盤"))
        XCTAssertFalse(ChartExploreCatalog.missingStubZh.contains("錯誤"))
        XCTAssertFalse(ChartExploreCatalog.missingStubZh.contains("失敗"))
    }

    // MARK: - Chart → Explore handoff

    func testOpenExploreFromChartSetsPendingLearnAndAnalytics() {
        store.openExploreFromChart(
            glossaryKey: "ziwei.star.紫微",
            titleHint: "紫微",
            chartSystem: .ziwei,
            highlight: .star("紫微"),
            offersDualNudge: false
        )
        XCTAssertEqual(store.pendingLearn?.glossaryKey, "ziwei.star.紫微")
        XCTAssertEqual(memory.count(of: .chartToExplore), 1)

        let consumed = store.consumePendingLearn()
        XCTAssertEqual(consumed?.glossaryKey, "ziwei.star.紫微")
        XCTAssertNil(store.pendingLearn)
        XCTAssertEqual(store.pendingChartReturn?.highlight.id, "紫微")
        XCTAssertEqual(store.pendingChartReturn?.chartSystem, .ziwei)
    }

    // MARK: - Explore → Chart restore

    func testReturnToChartRestoresModeAndHighlight() {
        store.openExploreFromChart(
            glossaryKey: "bazi.day_master",
            titleHint: "日主",
            chartSystem: .bazi,
            highlight: .dayMaster(),
            offersDualNudge: false
        )
        _ = store.consumePendingLearn()
        store.returnToChart()
        XCTAssertEqual(memory.count(of: .exploreToChart), 1)

        let restored = store.consumeChartReturn()
        XCTAssertEqual(restored?.chartSystem, .bazi)
        XCTAssertEqual(restored?.highlight.kind, .dayMaster)
        XCTAssertNil(store.pendingChartReturn)
    }

    // MARK: - Dual nudge once

    func testDualExplainToggleOnceNotPush() {
        let qiSha = ChartExploreCatalog.term(forKey: "ziwei.star.七殺")
        XCTAssertEqual(qiSha?.scope, .both)
        XCTAssertTrue(qiSha?.offersDualNudge == true)

        store.openExploreFromChart(
            glossaryKey: "ziwei.star.七殺",
            titleHint: "七殺",
            chartSystem: .ziwei,
            highlight: .star("七殺"),
            offersDualNudge: true
        )
        _ = store.consumePendingLearn()
        XCTAssertTrue(store.shouldOfferDualToggle(for: "ziwei.star.七殺"))

        let partner = store.toggleDualExplain(for: "ziwei.star.七殺")
        XCTAssertEqual(partner, "bazi.shishen")
        XCTAssertEqual(memory.count(of: .dualExplainToggle), 1)
        XCTAssertFalse(store.shouldOfferDualToggle(for: "ziwei.star.七殺"))

        // Second toggle is a no-op — no automatic multi-hop.
        XCTAssertNil(store.toggleDualExplain(for: "ziwei.star.七殺"))
        XCTAssertEqual(memory.count(of: .dualExplainToggle), 1)
    }

    func testNoAutomaticMultiHopFlag() {
        XCTAssertFalse(store.autoHopEnabled)
    }

    // MARK: - Analytics event names outside coreFunnel

    func testAnalyticsEventsOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.chartToExplore.rawValue, "chart_to_explore")
        XCTAssertEqual(AnalyticsEvent.exploreToChart.rawValue, "explore_to_chart")
        XCTAssertEqual(AnalyticsEvent.dualExplainToggle.rawValue, "dual_explain_toggle")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.chartToExplore))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreToChart))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dualExplainToggle))
    }
}
