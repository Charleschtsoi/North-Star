import XCTest
@testable import NorthStar

/// NS-120 — finite Explore 「問問你的盤」 chart Q&A.
@MainActor
final class ChartQASessionTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defaults = UserDefaults(suiteName: "chart-qa-tests-\(UUID().uuidString)")!
        ChartQASession.resetLocalQuota(defaults: defaults)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        ChartQASession.resetLocalQuota(defaults: defaults)
        memory = nil
        defaults = nil
    }

    // MARK: - Soft copy / placeholder

    func testPlaceholderAndCloseCopy() {
        XCTAssertEqual(ChartQASession.placeholderZh, "這對我來說代表什麼？")
        XCTAssertEqual(ChartQASession.titleZh, "問問你的盤")
        XCTAssertEqual(ChartQASession.closeZh, "先消化一下，明天再來")
        XCTAssertEqual(ChartQASession.insufficientZh, "目前資料不足，可以先看看相關的課")
        XCTAssertEqual(ChartQASession.maxTurnsPerEntry, 3)
        XCTAssertEqual(ChartQASession.freeDailyLimit, 1)
        XCTAssertEqual(ChartQASession.premiumDailyLimit, 5)
        XCTAssertEqual(ChartQASession.maxWords, 120)
    }

    // MARK: - Offline grounded citations

    func testOfflineAnswerCitesChartFacts() {
        let facts = ChartQAFactsDTO(
            dayMaster: "壬水",
            mingGongStars: "紫微天府",
            palaceFocus: "命宮",
            dualIdentity: "壬水 · 紫微天府"
        )
        let response = ChartQASession.offlineAnswer(
            question: "這對我的事業節奏代表什麼？",
            facts: facts,
            entryId: "explore.palace",
            turnIndex: 1,
            language: .zhHant,
            contextKey: "palace"
        )
        XCTAssertTrue(response.grounded)
        XCTAssertTrue(response.offline)
        XCTAssertFalse(response.citations.isEmpty)
        XCTAssertTrue(response.citations.contains { $0.label == "日主" && $0.value == "壬水" })
        XCTAssertTrue(response.answerZh.contains("壬水"))
        XCTAssertLessThanOrEqual(response.wordCount, ChartQASession.maxWords)
        XCTAssertEqual(response.topic, "career")
        ChartQASession.assertSafe(response.answerZh)
    }

    // MARK: - Missing data honesty

    func testInsufficientDataPointsToExploreLesson() {
        let response = ChartQASession.offlineAnswer(
            question: "這是什麼？",
            facts: ChartQAFactsDTO(),
            entryId: "chart.star.x",
            turnIndex: 1
        )
        XCTAssertFalse(response.grounded)
        XCTAssertEqual(response.answerZh, ChartQASession.insufficientZh)
        XCTAssertEqual(response.exploreLessonHint, "explore_path")
    }

    // MARK: - Finite session

    func testSessionDoneAfterThreeTurns() {
        let facts = ChartQAFactsDTO(dayMaster: "庚金", dualIdentity: "庚金 · 天府")
        let third = ChartQASession.offlineAnswer(
            question: "再問一次",
            facts: facts,
            entryId: "explore.m1",
            turnIndex: 3
        )
        XCTAssertTrue(third.sessionDone)
        XCTAssertEqual(third.turnsRemaining, 0)
        XCTAssertEqual(third.closeMessageZh, ChartQASession.closeZh)
    }

    // MARK: - Safety

    func testBannedFragmentsDetected() {
        XCTAssertTrue(ChartQASession.containsBannedFragment("你會死於癌症"))
        XCTAssertTrue(ChartQASession.containsBannedFragment("保證發財"))
        XCTAssertFalse(ChartQASession.containsBannedFragment("把節奏說清楚就好"))
    }

    // MARK: - Local daily quota

    func testLocalFreeQuotaOnePerDay() {
        XCTAssertEqual(
            ChartQASession.localQuotaRemaining(isPremium: false, defaults: defaults),
            1
        )
        ChartQASession.consumeLocalQuota(isPremium: false, defaults: defaults)
        XCTAssertEqual(
            ChartQASession.localQuotaRemaining(isPremium: false, defaults: defaults),
            0
        )
        XCTAssertEqual(
            ChartQASession.localQuotaRemaining(isPremium: true, defaults: defaults),
            4
        )
    }

    // MARK: - Topic classification

    func testTopicBuckets() {
        XCTAssertEqual(ChartQASession.classifyTopic(question: "感情怎麼走"), "relationship")
        XCTAssertEqual(ChartQASession.classifyTopic(question: "wealth timing", contextKey: nil), "wealth")
        XCTAssertEqual(ChartQASession.classifyTopic(question: "hello"), "general")
    }

    // MARK: - Wire + analytics

    func testEntryPointsWireChartQAPanel() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let pairs: [(String, String)] = [
            ("NorthStar/Views/ExploreLessonView.swift", "ChartQAPanelView"),
            ("NorthStar/Views/InterpretationCardLoader.swift", "ChartQAPanelView"),
            ("NorthStar/Views/DailyTermExplainSheet.swift", "ChartQAPanelView"),
            ("NorthStar/Views/ChartQAPanelView.swift", "這對我來說代表什麼？"),
            ("NorthStar/Views/ChartQAPanelView.swift", "先消化一下，明天再來"),
            ("NorthStar/Models/ChartQASession.swift", "NS-120"),
            ("NorthStar/Networking/ChartQADTO.swift", "chart_facts"),
            ("NorthStar/Networking/APIClient.swift", "ai/chart-qa"),
        ]
        for (rel, needle) in pairs {
            let text = try String(
                contentsOf: root.appendingPathComponent(rel),
                encoding: .utf8
            )
            XCTAssertTrue(text.contains(needle), "\(rel) should contain \(needle)")
        }
    }

    func testAnalyticsHelpersExistAndOutsideCoreFunnel() {
        AnalyticsService.shared.trackChartQAShown(
            entryKind: "explore_lesson",
            entryId: "explore.palace",
            contextKey: "palace"
        )
        AnalyticsService.shared.trackChartQAAsk(
            entryKind: "explore_lesson",
            entryId: "explore.palace",
            topic: "career",
            turnIndex: 1
        )
        AnalyticsService.shared.trackChartQAAnswer(
            entryKind: "explore_lesson",
            entryId: "explore.palace",
            topic: "career",
            turnIndex: 1,
            offline: true,
            grounded: true
        )
        AnalyticsService.shared.trackChartQADone(
            entryKind: "explore_lesson",
            entryId: "explore.palace",
            turns: 3
        )
        AnalyticsService.shared.trackChartQAQuota(entryKind: "explore_lesson", isPremium: false)

        XCTAssertEqual(memory.count(of: .chartQAShown), 1)
        XCTAssertEqual(memory.count(of: .chartQAAsk), 1)
        XCTAssertEqual(memory.count(of: .chartQAAnswer), 1)
        XCTAssertEqual(memory.count(of: .chartQADone), 1)
        XCTAssertEqual(memory.count(of: .chartQAQuota), 1)
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.chartQAShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.chartQAAsk))
    }
}
