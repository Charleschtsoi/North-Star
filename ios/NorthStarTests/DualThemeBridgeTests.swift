import XCTest
@testable import NorthStar

/// NS-148 — Explore 「同一件事 · 兩種說法」 dual-system life-theme bridge.
@MainActor
final class DualThemeBridgeTests: XCTestCase {
    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        DualThemeBridgeProgressStore.reset()
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        DualThemeBridgeProgressStore.reset()
        memory = nil
    }

    // MARK: - Finite catalog

    func testFreeCatalogIsExactlyFourThemes() {
        XCTAssertTrue(DualThemeBridge.isFiniteFreeCatalog)
        XCTAssertEqual(DualThemeBridge.catalog.count, DualThemeBridge.freeThemeCap)
        XCTAssertEqual(DualThemeBridge.freeThemeCap, 4)
        let titles = DualThemeBridge.catalog.map(\.themeId.titleZh)
        XCTAssertEqual(titles, ["事業", "財運", "感情", "身心"])
    }

    func testSectionCopyIsCalmDualBridge() {
        XCTAssertEqual(DualThemeBridge.SoftCopy.sectionTitleZh, "同一件事 · 兩種說法")
        XCTAssertEqual(DualThemeBridge.SoftCopy.baziPanelZh, "八字怎麼說")
        XCTAssertEqual(DualThemeBridge.SoftCopy.ziweiPanelZh, "紫微怎麼說")
        XCTAssertEqual(DualThemeBridge.SoftCopy.primaryCTAZh, "在你的盤上看看")
        XCTAssertEqual(DualThemeBridge.SoftCopy.expandZh, "想學再說")
        XCTAssertFalse(DualThemeBridge.SoftCopy.secondaryDailyZh.isEmpty)
    }

    // MARK: - Panel budget + ban list

    func testPanelsWithinSixtyWordsAndCopySafe() {
        for card in DualThemeBridge.catalog {
            XCTAssertTrue(
                DualThemeBridge.panelWithinBudget(card.baziPlainZh),
                "\(card.themeId) bazi over budget"
            )
            XCTAssertTrue(
                DualThemeBridge.panelWithinBudget(card.ziweiPlainZh),
                "\(card.themeId) ziwei over budget"
            )
            XCTAssertTrue(DualThemeBridge.isCopySafe(card.plainQuestionZh))
            XCTAssertTrue(DualThemeBridge.isCopySafe(card.baziPlainZh), card.baziPlainZh)
            XCTAssertTrue(DualThemeBridge.isCopySafe(card.ziweiPlainZh), card.ziweiPlainZh)
            XCTAssertTrue(DualThemeBridge.isCopySafe(DualThemeBridge.SoftCopy.complementNoteZh))
        }
    }

    func testBanListCoversNS148Phrases() {
        XCTAssertTrue(DualThemeBridge.containsBannedFragment("你們不合"))
        XCTAssertTrue(DualThemeBridge.containsBannedFragment("注定分手"))
        XCTAssertTrue(DualThemeBridge.containsBannedFragment("which is more accurate"))
        XCTAssertTrue(DualThemeBridge.containsBannedFragment("better fate"))
        XCTAssertTrue(DualThemeBridge.containsBannedFragment("保證獲利"))
        XCTAssertTrue(DualThemeBridge.containsBannedFragment("開運商品"))
        XCTAssertFalse(DualThemeBridge.containsBannedFragment("兩張地圖，同一件事"))
    }

    // MARK: - Chart handoff (NS-69)

    func testChartHandoffTargetsDomainPalace() {
        let wealth = DualThemeBridge.card(for: .wealth)!
        XCTAssertEqual(wealth.chartHandoff.chartSystem, .ziwei)
        XCTAssertEqual(wealth.chartHandoff.highlight.kind, .palace)
        XCTAssertEqual(wealth.chartHandoff.highlight.id, "財帛")
        XCTAssertEqual(wealth.chartHandoff.glossaryKey, "ziwei.palace.財帛")

        let career = DualThemeBridge.card(for: .career)!
        XCTAssertEqual(career.chartHandoff.highlight.id, "官祿")

        let love = DualThemeBridge.card(for: .relationship)!
        XCTAssertEqual(love.chartHandoff.highlight.id, "夫妻")

        let body = DualThemeBridge.card(for: .bodyMind)!
        XCTAssertEqual(body.chartHandoff.highlight.id, "疾厄")
    }

    // MARK: - Natal-tied 術語 (NS-134 pattern)

    func testNatalTermsPreferPalaceMajorsWithoutFullDump() {
        let card = DualThemeBridge.card(for: .wealth)!
        let palaceTW = PalacePayload(
            index: 4,
            name: "財帛",
            branch: "午",
            branchIndex: 6,
            isLife: false,
            isBody: false,
            stars: [
                PalaceStar(nameZh: "武曲", className: "major", sihua: nil, brightness: nil),
                PalaceStar(nameZh: "貪狼", className: "major", sihua: nil, brightness: nil),
                PalaceStar(nameZh: "文昌", className: "auxiliary", sihua: nil, brightness: nil),
                PalaceStar(nameZh: "天機", className: "major", sihua: nil, brightness: nil),
            ]
        )
        let natal = DualThemeBridge.resolveNatalTerms(
            card: card,
            dayMaster: "壬水",
            ziweiPalaces: [palaceTW]
        )
        XCTAssertFalse(natal.usedGenericFallback)
        XCTAssertEqual(natal.baziPlacementZh?.contains("壬水"), true)
        // At most two majors — never full star dump.
        let ziwei = natal.ziweiPlacementZh ?? ""
        XCTAssertTrue(ziwei.contains("財帛"))
        XCTAssertTrue(ziwei.contains("武曲"))
        XCTAssertTrue(ziwei.contains("貪狼"))
        XCTAssertFalse(ziwei.contains("天機"), "must cap majors at 2")
        XCTAssertFalse(ziwei.contains("文昌"))
    }

    func testMissingNatalFallsBackGeneric() {
        let card = DualThemeBridge.card(for: .career)!
        let natal = DualThemeBridge.resolveNatalTerms(
            card: card,
            dayMaster: nil,
            ziweiPalaces: nil
        )
        XCTAssertTrue(natal.usedGenericFallback)
        let content = DualThemeBridge.progressiveContent(for: card, natal: natal)
        XCTAssertTrue(content.isDualSystem)
        XCTAssertEqual(content.termDetails.count, 2)
        XCTAssertTrue(content.termDetails.contains { $0.system == .bazi })
        XCTAssertTrue(content.termDetails.contains { $0.system == .ziwei })
    }

    // MARK: - Finite session / adjacent nudge

    func testAdjacentNudgeOnlyAfterCloseNeverAutoplaysLoop() {
        XCTAssertEqual(DualThemeBridge.adjacentTheme(after: .career), .wealth)
        XCTAssertEqual(DualThemeBridge.adjacentTheme(after: .wealth), .relationship)
        XCTAssertEqual(DualThemeBridge.adjacentTheme(after: .relationship), .bodyMind)
        XCTAssertNil(DualThemeBridge.adjacentTheme(after: .bodyMind))
    }

    func testProgressStoreMarksCompletedWithoutXP() {
        DualThemeBridgeProgressStore.markCompleted(.wealth)
        XCTAssertTrue(DualThemeBridgeProgressStore.completedIds().contains("wealth"))
        DualThemeBridgeProgressStore.reset()
        XCTAssertTrue(DualThemeBridgeProgressStore.completedIds().isEmpty)
    }

    // MARK: - Analytics funnel

    func testBridgeAnalyticsOutsideCoreFunnel() {
        AnalyticsService.shared.trackExploreBridgeOpen(themeId: "wealth")
        AnalyticsService.shared.trackExploreBridgeComplete(themeId: "wealth")
        AnalyticsService.shared.trackExploreBridgeChartToggle(themeId: "wealth", chartSystem: "ziwei")
        AnalyticsService.shared.trackExploreBridgeNudgeShown(themeId: "wealth", nextThemeId: "relationship")
        AnalyticsService.shared.trackExploreBridgeDailyReturn(themeId: "wealth")

        let names = memory.events.map(\.name)
        XCTAssertTrue(names.contains("explore_bridge_open"))
        XCTAssertTrue(names.contains("explore_bridge_complete"))
        XCTAssertTrue(names.contains("explore_bridge_chart_toggle"))
        XCTAssertTrue(names.contains("explore_bridge_nudge_shown"))
        XCTAssertTrue(names.contains("explore_bridge_daily_return"))

        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreBridgeOpen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreBridgeComplete))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreBridgeChartToggle))
        XCTAssertEqual(AnalyticsEvent.exploreBridgeOpen.titleZh, "開啟同一件事橋接")
        XCTAssertEqual(AnalyticsEvent.exploreBridgeComplete.titleZh, "完成雙說法面板")
        XCTAssertEqual(AnalyticsEvent.exploreBridgeChartToggle.titleZh, "從橋接切換命盤")
    }

    func testHandoffStorePrepareChartReturn() {
        let store = ChartExploreHandoffStore()
        store.prepareChartReturn(
            glossaryKey: "ziwei.palace.財帛",
            chartSystem: .ziwei,
            highlight: .palace("財帛")
        )
        let ctx = store.consumeChartReturn()
        XCTAssertEqual(ctx?.glossaryKey, "ziwei.palace.財帛")
        XCTAssertEqual(ctx?.chartSystem, .ziwei)
        XCTAssertEqual(ctx?.highlight.id, "財帛")
    }
}
