import XCTest
@testable import NorthStar

/// NS-99 — Morning first-viewport 「今日一句」 skim hierarchy.
@MainActor
final class MorningLeadTests: XCTestCase {
    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    // MARK: - Resolve / dual-aware

    func testResolveBuildsLeadSupportAndDualPeek() {
        let guidance = DailyGuidance(
            headline: "今天先別急著說服別人",
            body: "力氣先留一點給自己。對自己說清楚一句真話。",
            focus: "自持",
            doList: ["寫下一句"],
            dontList: ["越解釋越求認同"],
            categories: [],
            invitation: "你，打開北辰。",
            dayMasterLabelZh: "壬水",
            dayPillarLabel: "甲子",
            tenGodZh: "偏財"
        )
        let content = MorningLead.resolve(
            guidance: guidance,
            ziweiClause: "今日流日入夫妻宮",
            language: .zhHant
        )
        XCTAssertEqual(content.lead, "今天先別急著說服別人")
        XCTAssertFalse(content.supporting.isEmpty)
        XCTAssertTrue(content.supporting.count <= 40)
        XCTAssertTrue(content.baziClause.contains("壬水"))
        XCTAssertTrue(content.ziweiClause.contains("夫妻宮"))
        XCTAssertTrue(content.isDualAware)
        XCTAssertFalse(content.isSkeleton)
    }

    func testSupportingClauseIsSingleLineBounded() {
        let long = String(repeating: "今日先安頓自己再往外走。", count: 4)
        let clause = MorningLead.supportingClause(from: long, language: .zhHant, maxChars: 36)
        XCTAssertTrue(clause.count <= 37) // max + optional ellipsis
        XCTAssertFalse(clause.contains("\n"))
    }

    func testBannedLeadSanitizedToSkeleton() {
        let guidance = DailyGuidance(
            headline: "今天大凶別出門",
            body: "先停一下。",
            focus: "自持",
            doList: [],
            dontList: [],
            categories: [],
            invitation: ""
        )
        let content = MorningLead.resolve(
            guidance: guidance,
            ziweiClause: nil,
            language: .zhHant
        )
        XCTAssertTrue(content.lead.isEmpty)
        XCTAssertTrue(content.isSkeleton)
        XCTAssertTrue(MorningLead.containsBannedLead("大凶警告"))
    }

    func testDualAwareWhenPeekPairPresent() {
        XCTAssertTrue(
            MorningLead.isDualAware(
                lead: "先對自己說一句真話",
                bazi: "壬水 · 流日甲子",
                ziwei: "今日流日入財帛宮"
            )
        )
    }

    // MARK: - Copy / CTAs

    func testCopyBilingualPeekAndDone() {
        XCTAssertEqual(MorningLead.SoftCopy.peekLabelZh, "八字 · 紫微")
        XCTAssertEqual(MorningLead.SoftCopy.doneCTAZh, "今日已讀")
        XCTAssertFalse(MorningLead.SoftCopy.peekLabelEn.isEmpty)
        XCTAssertFalse(MorningLead.SoftCopy.doneCTAEn.isEmpty)
    }

    // MARK: - Analytics outside coreFunnel

    func testAnalyticsEventsOutsideCoreFunnel() {
        XCTAssertEqual(
            AnalyticsEvent.dailyFirstViewportImpression.rawValue,
            "daily_first_viewport_impression"
        )
        XCTAssertEqual(AnalyticsEvent.dualPeekTap.rawValue, "dual_peek_tap")
        XCTAssertEqual(
            AnalyticsEvent.timeToFirstGuidanceMs.rawValue,
            "time_to_first_guidance_ms"
        )
        XCTAssertFalse(
            AnalyticsEvent.coreFunnel.contains(.dailyFirstViewportImpression)
        )
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dualPeekTap))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.timeToFirstGuidanceMs))

        AnalyticsService.shared.trackDailyFirstViewportImpression(
            dualAware: true,
            isSkeleton: false
        )
        AnalyticsService.shared.trackDualPeekTap()
        AnalyticsService.shared.trackTimeToFirstGuidanceMs(42)
        XCTAssertEqual(memory.count(of: .dailyFirstViewportImpression), 1)
        XCTAssertEqual(memory.count(of: .dualPeekTap), 1)
        XCTAssertEqual(memory.count(of: .timeToFirstGuidanceMs), 1)
        XCTAssertEqual(memory.events[0].properties["dual_aware"], "true")
        XCTAssertEqual(memory.events[2].properties["ms"], "42")
    }

    // MARK: - DailyHome wiring (source contract)

    func testDailyHomeWiresMorningLeadHierarchy() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let daily = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("MorningLeadView"))
        XCTAssertTrue(daily.contains("MorningLead.resolve"))
        XCTAssertTrue(daily.contains("hero(guidance)"))
        XCTAssertTrue(daily.contains("depthBelowFold"))
        XCTAssertTrue(daily.contains("trackDailyFirstViewportImpression"))
        XCTAssertTrue(daily.contains("trackDualPeekTap"))
        XCTAssertTrue(daily.contains("trackTimeToFirstGuidanceMs"))
        // Scores / 宜忌 remain, but below MorningLead depth marker.
        XCTAssertTrue(daily.contains("weatherScores(guidance)"))
        XCTAssertTrue(daily.contains("yiJi(guidance)"))
        let leadIdx = daily.index(of: "MorningLeadView")!
        let weatherIdx = daily.index(of: "weatherScores(guidance)")!
        let yiJiIdx = daily.index(of: "yiJi(guidance)")!
        XCTAssertTrue(leadIdx < weatherIdx)
        XCTAssertTrue(leadIdx < yiJiIdx)
        // No casino TabView meters in hero path.
        XCTAssertFalse(daily.contains("TabView"))
        let codeOnly = daily
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        XCTAssertFalse(codeOnly.contains("softStreak"))
        XCTAssertFalse(codeOnly.contains("連續回來"))
    }

    func testMorningLeadViewHasSkeletonAndPeekIdentifiers() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let view = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/MorningLeadView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(view.contains("morningLead.surface"))
        XCTAssertTrue(view.contains("morningLead.dualPeek"))
        XCTAssertTrue(view.contains("morningLead.markDone"))
        XCTAssertTrue(view.contains("morningLead.skeleton") || view.contains("leadSkeleton"))
        XCTAssertFalse(view.contains("ProgressView"))
        XCTAssertFalse(view.contains("SoftPaywall"))
    }
}

private extension String {
    func index(of substring: String) -> Int? {
        guard let range = range(of: substring) else { return nil }
        return distance(from: startIndex, to: range.lowerBound)
    }
}
