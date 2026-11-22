import XCTest
@testable import NorthStar

/// NS-117 — Daily 「兩種天氣」 soft dual-lens when 八字×紫微 diverge.
@MainActor
final class DailySoftDivergenceTests: XCTestCase {
    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    // MARK: - Payload-driven state

    func testAbsentOrNoneHidesChrome() {
        XCTAssertNil(DailySoftDivergence.resolve(payload: nil))
        XCTAssertNil(DailySoftDivergence.resolve(payload: .none))
        XCTAssertNil(DailySoftDivergence.resolve(
            payload: DailySoftDivergence.Payload(
                divergence: nil,
                baziLens: "x",
                ziweiLens: "y",
                bridge: "z"
            )
        ))
        XCTAssertNil(DailySoftDivergence.resolve(
            payload: DailySoftDivergence.Payload(
                divergence: "NONE",
                baziLens: "八字一句。",
                ziweiLens: "紫微一句。",
                bridge: "橋接。"
            )
        ))
        XCTAssertEqual(DailySoftDivergence.parseState(nil), .none)
        XCTAssertEqual(DailySoftDivergence.parseState(""), .none)
        XCTAssertEqual(DailySoftDivergence.parseState("unknown"), .none)
    }

    func testSoftWithCompleteLensesResolves() {
        let content = DailySoftDivergence.resolve(payload: .fixtureSoft)
        XCTAssertNotNil(content)
        XCTAssertFalse(content!.baziLens.isEmpty)
        XCTAssertFalse(content!.ziweiLens.isEmpty)
        XCTAssertFalse(content!.bridge.isEmpty)
        XCTAssertLessThanOrEqual(content!.baziLens.count, DailySoftDivergence.maxCharsPerLens + 1)
        XCTAssertLessThanOrEqual(content!.ziweiLens.count, DailySoftDivergence.maxCharsPerLens + 1)
        XCTAssertLessThanOrEqual(content!.bridge.count, DailySoftDivergence.maxCharsBridge + 1)
        XCTAssertEqual(DailySoftDivergence.parseState("soft"), .soft)
        XCTAssertEqual(DailySoftDivergence.parseState("SOFT"), .soft)
    }

    func testSoftIncompleteLensesHideChrome() {
        XCTAssertNil(DailySoftDivergence.resolve(
            payload: DailySoftDivergence.Payload(
                divergence: "soft",
                baziLens: "只有八字。",
                ziweiLens: nil,
                bridge: "橋。"
            )
        ))
        XCTAssertNil(DailySoftDivergence.resolve(
            payload: DailySoftDivergence.Payload(
                divergence: "soft",
                baziLens: "  ",
                ziweiLens: "紫微。",
                bridge: "橋。"
            )
        ))
        XCTAssertNil(DailySoftDivergence.resolve(
            payload: DailySoftDivergence.Payload(
                divergence: "soft",
                baziLens: "八字。",
                ziweiLens: "紫微。",
                bridge: ""
            )
        ))
    }

    // MARK: - Copy / ban list

    func testLabelIsCalmLiangZhongTianQi() {
        XCTAssertEqual(DailySoftDivergence.SoftCopy.labelZh, "兩種天氣")
        XCTAssertFalse(DailySoftDivergence.SoftCopy.labelEn.isEmpty)
        XCTAssertTrue(DailySoftDivergence.isCalmLabel(DailySoftDivergence.SoftCopy.labelZh))
        XCTAssertFalse(DailySoftDivergence.isCalmLabel("大凶衝突"))
        XCTAssertFalse(DailySoftDivergence.isCalmLabel("pick the true fate"))
        XCTAssertFalse(DailySoftDivergence.containsBannedFragment("兩種天氣"))
    }

    func testBanListCoversNS117Phrases() {
        XCTAssertTrue(DailySoftDivergence.containsBannedFragment("互相矛盾所以不准"))
        XCTAssertTrue(DailySoftDivergence.containsBannedFragment("pick the true fate"))
        XCTAssertTrue(DailySoftDivergence.containsBannedFragment("今天大凶"))
        XCTAssertTrue(DailySoftDivergence.containsBannedFragment("unlock the hidden conflict"))
        let cleaned = DailySoftDivergence.sanitize("互相矛盾所以不准，今天大凶")
        XCTAssertFalse(cleaned.contains("互相矛盾所以不准"))
        XCTAssertFalse(cleaned.contains("大凶"))
    }

    func testGuidancePayloadFieldDefaultsToNoneChrome() {
        let guidance = DailyGuidance(
            headline: "先安頓自己",
            body: "慢半拍也沒關係。",
            focus: "自持",
            doList: [],
            dontList: [],
            categories: [],
            invitation: ""
        )
        XCTAssertNil(guidance.softDivergence)
        XCTAssertNil(DailySoftDivergence.resolve(payload: guidance.softDivergence))

        let soft = DailyGuidance(
            headline: "先安頓自己",
            body: "慢半拍也沒關係。",
            focus: "自持",
            doList: [],
            dontList: [],
            categories: [],
            invitation: "",
            softDivergence: .fixtureSoft
        )
        XCTAssertNotNil(DailySoftDivergence.resolve(payload: soft.softDivergence))
    }

    // MARK: - Free readable / no paywall blur (source contracts)

    func testViewNoPaywallBlurOrConflictStyling() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let viewURL = root.appendingPathComponent("NorthStar/Views/DailySoftDivergenceView.swift")
        let source = try String(contentsOf: viewURL, encoding: .utf8)
        let codeOnly = source
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        XCTAssertTrue(source.contains("struct DailySoftDivergenceView"))
        XCTAssertTrue(source.contains("兩種天氣") || source.contains("labelZh"))
        XCTAssertFalse(codeOnly.contains("SoftPaywall"))
        XCTAssertFalse(codeOnly.contains("blur(radius: 8)"))
        XCTAssertFalse(codeOnly.contains("blur(radius: 12)"))
        XCTAssertFalse(codeOnly.contains("Color.red"))
        XCTAssertFalse(codeOnly.contains("cinnabarAlert"))
        XCTAssertTrue(source.contains("blur(radius: 0)") || source.contains("Never blur"))
        XCTAssertEqual(DailySoftDivergence.SoftCopy.freeReadableNoteZh, "免費可讀")
    }

    // MARK: - Placement below fold (NS-99)

    func testDailyHomeWiresDivergenceBelowFoldNotHero() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let dailyURL = root.appendingPathComponent("NorthStar/Views/DailyHomeView.swift")
        let source = try String(contentsOf: dailyURL, encoding: .utf8)
        XCTAssertTrue(source.contains("DailySoftDivergenceView"))
        XCTAssertTrue(source.contains("softDivergenceSection"))
        XCTAssertTrue(source.contains("depthBelowFold"))

        let heroStart = try XCTUnwrap(source.range(of: "private func hero("))
        let heroEnd = try XCTUnwrap(
            source.range(of: "private func depthBelowFold", range: heroStart.upperBound..<source.endIndex)
        )
        let heroBody = String(source[heroStart.lowerBound..<heroEnd.lowerBound])
        XCTAssertFalse(heroBody.contains("DailySoftDivergenceView"))
        XCTAssertFalse(heroBody.contains("兩種天氣"))
        XCTAssertFalse(heroBody.contains("softDivergenceSection"))

        let depthIdx = try XCTUnwrap(source.range(of: "softDivergenceSection(guidance)"))
        let weatherIdx = try XCTUnwrap(source.range(of: "weatherScores(guidance)"))
        XCTAssertLessThan(depthIdx.lowerBound, weatherIdx.lowerBound)
    }

    // MARK: - Analytics outside coreFunnel

    func testAnalyticsEventsOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.dailyDivergenceShown.rawValue, "daily_divergence_shown")
        XCTAssertEqual(AnalyticsEvent.dailyDivergenceBaziFocus.rawValue, "daily_divergence_bazi_focus")
        XCTAssertEqual(AnalyticsEvent.dailyDivergenceZiweiFocus.rawValue, "daily_divergence_ziwei_focus")
        XCTAssertEqual(
            AnalyticsEvent.dailyDivergenceChartHandoff.rawValue,
            "daily_divergence_chart_handoff"
        )
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyDivergenceShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyDivergenceBaziFocus))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyDivergenceZiweiFocus))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyDivergenceChartHandoff))

        AnalyticsService.shared.trackDailyDivergenceShown()
        AnalyticsService.shared.trackDailyDivergenceBaziFocus()
        AnalyticsService.shared.trackDailyDivergenceZiweiFocus()
        AnalyticsService.shared.trackDailyDivergenceChartHandoff(destination: "charts")
        XCTAssertEqual(memory.count(of: .dailyDivergenceShown), 1)
        XCTAssertEqual(memory.count(of: .dailyDivergenceBaziFocus), 1)
        XCTAssertEqual(memory.count(of: .dailyDivergenceZiweiFocus), 1)
        XCTAssertEqual(memory.count(of: .dailyDivergenceChartHandoff), 1)
    }
}
