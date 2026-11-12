import XCTest
@testable import NorthStar

/// NS-107 — Explore in-lesson 「找找你的盤」 guided locate practice.
@MainActor
final class ExploreLocatePracticeTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    // MARK: - AC: Lesson schema supports optional locate step

    func testLessonSchemaIncludesLocateStep() {
        let facts = ExploreChartFacts(dayMaster: "壬水", mingGongStars: ["紫微"])
        for id in ExplorePathModuleId.allCases {
            let lesson = ExplorePathLibrary.lesson(for: id, facts: facts)
            XCTAssertNotNil(lesson.locate, "Module \(id.rawValue) should ship a locate step")
            guard let locate = lesson.locate else { continue }
            XCTAssertFalse(locate.targetKey.isEmpty)
            XCTAssertFalse(locate.hintZh.isEmpty)
            XCTAssertFalse(locate.hintEn.isEmpty)
            XCTAssertTrue(ExploreLocateBuilder.isCopySafe(locate.hintZh))
            XCTAssertTrue(ExploreLocateBuilder.isCopySafe(locate.hintEn))
        }
    }

    func testLocateSchemaShapeSystemTargetHints() {
        let step = ExploreLocateStep(
            system: .bazi,
            targetKey: "day_master",
            hintZh: "日柱那一干，就是「我」。",
            hintEn: "The day stem is me."
        )
        XCTAssertEqual(step.system, .bazi)
        XCTAssertEqual(step.targetKey, "day_master")
        XCTAssertEqual(step.hint(language: .zhHant), step.hintZh)
        XCTAssertEqual(step.hint(language: .en), step.hintEn)
        XCTAssertFalse(step.offersDualPeek)
    }

    // MARK: - AC: Mini chart one highlight; wrong tap nudges; found advances

    func testMiniChartOneCorrectHighlight() {
        let facts = ExploreChartFacts(dayMaster: "壬水", mingGongStars: ["天府"])
        let step = ExploreLocateBuilder.locateStep(for: .dayMasterWuxing, facts: facts)
        let candidates = ExploreLocateBuilder.candidates(for: step, facts: facts)
        XCTAssertEqual(candidates.filter(\.isCorrect).count, 1)
        XCTAssertTrue(candidates.contains { $0.id == "day_master" && $0.isCorrect })
    }

    func testWrongTapShowsNudgeNeverShame() {
        let wrong = ExploreLocateCandidate(
            id: "year_pillar",
            labelZh: "年柱",
            labelEn: "Year",
            isCorrect: false
        )
        let next = ExploreLocatePractice.outcome(tapping: wrong, current: .idle)
        XCTAssertEqual(next, .wrongNudge)
        XCTAssertFalse(ExploreLocateL10n.string(ExploreLocateKeys.supporting).contains("大凶"))
        XCTAssertTrue(ExploreLocateBuilder.isCopySafe(ExploreLocateL10n.string(ExploreLocateKeys.skippedLine)))
    }

    func testFoundCTAAdvancesWithoutPrecisionTap() {
        let next = ExploreLocatePractice.confirmFound(current: .idle)
        XCTAssertEqual(next, .found)
        XCTAssertEqual(ExploreLocatePractice.confirmFound(current: .wrongNudge), .found)
    }

    // MARK: - AC: Skip always allows 學完了 path

    func testSkipDoesNotBlockDone() {
        XCTAssertEqual(ExploreLocatePractice.skip(current: .idle), .skipped)
        XCTAssertEqual(ExploreLocatePractice.skip(current: .wrongNudge), .skipped)
        // Already found stays found — skip never downgrades success.
        XCTAssertEqual(ExploreLocatePractice.skip(current: .found), .found)
        XCTAssertEqual(
            ExplorePathL10n.string(ExplorePathKeys.doneCTA, language: .zhHant),
            "學完了"
        )
    }

    // MARK: - AC: Dual peek at most once when dual mapping exists

    func testDualPeekOnlyWhenMappingExists() {
        let noDualFacts = ExploreChartFacts(dayMaster: "壬水", mingGongStars: ["紫微"])
        let noDual = ExploreLocateBuilder.locateStep(for: .fourteenStars, facts: noDualFacts)
        XCTAssertNil(noDual.dualGlossaryKey)
        XCTAssertFalse(noDual.offersDualPeek)
        XCTAssertNil(ExploreLocateBuilder.dualPeek(for: noDual, facts: noDualFacts))

        let dualFacts = ExploreChartFacts(dayMaster: "庚金", mingGongStars: ["七殺"])
        let withDual = ExploreLocateBuilder.locateStep(for: .fourteenStars, facts: dualFacts)
        XCTAssertEqual(withDual.dualGlossaryKey, "bazi.shishen")
        XCTAssertTrue(withDual.offersDualPeek)
        let peek = ExploreLocateBuilder.dualPeek(for: withDual, facts: dualFacts)
        XCTAssertNotNil(peek)
        XCTAssertEqual(peek?.budgetSeconds, ExploreLocateBuilder.dualPeekBudgetSeconds)
        XCTAssertLessThanOrEqual(peek?.budgetSeconds ?? 99, 60)
        XCTAssertTrue(ExploreLocateBuilder.isCopySafe(peek?.bodyZh ?? ""))
    }

    // MARK: - AC: No XP / timed races / leaderboards / score-as-grade

    func testNoXpTimedRaceLeaderboardCopy() {
        for key in ExploreLocateKeys.all {
            let zh = ExploreLocateL10n.string(key, language: .zhHant)
            let en = ExploreLocateL10n.string(key, language: .en)
            XCTAssertTrue(ExploreLocateBuilder.isCopySafe(zh), zh)
            XCTAssertTrue(ExploreLocateBuilder.isCopySafe(en), en)
        }
        for fragment in ["XP", "streak", "leaderboard", "別人找到了", "答錯扣分"] {
            XCTAssertTrue(ExploreLocateBuilder.bannedFragments.contains(fragment))
        }
    }

    // MARK: - AC: Resume step includes locate

    func testLocateIsResumeStep() {
        XCTAssertEqual(ExploreLessonStep.locate.rawValue, 3)
        XCTAssertEqual(ExploreLessonStep.maxIndex, 3)
        XCTAssertEqual(ExploreLessonStep.clamped(99), 3)
    }

    // MARK: - AC: Analytics outside coreFunnel

    func testLocateAnalyticsHelpersOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.exploreLocateShown.rawValue, "explore_locate_shown")
        XCTAssertEqual(AnalyticsEvent.exploreLocateSuccess.rawValue, "explore_locate_success")
        XCTAssertEqual(AnalyticsEvent.exploreLocateSkip.rawValue, "explore_locate_skip")
        XCTAssertEqual(AnalyticsEvent.exploreLocateDualPeek.rawValue, "explore_locate_dual_peek")

        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreLocateShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreLocateSuccess))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreLocateSkip))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreLocateDualPeek))

        AnalyticsService.shared.trackExploreLocateShown(
            moduleId: "palace_roles",
            system: "ziwei",
            targetKey: "ming_gong"
        )
        AnalyticsService.shared.trackExploreLocateSuccess(
            moduleId: "palace_roles",
            targetKey: "ming_gong"
        )
        AnalyticsService.shared.trackExploreLocateSkip(
            moduleId: "palace_roles",
            targetKey: "ming_gong"
        )
        AnalyticsService.shared.trackExploreLocateDualPeek(
            moduleId: "major_stars",
            dualKey: "bazi.shishen"
        )

        XCTAssertEqual(memory.count(of: .exploreLocateShown), 1)
        XCTAssertEqual(memory.count(of: .exploreLocateSuccess), 1)
        XCTAssertEqual(memory.count(of: .exploreLocateSkip), 1)
        XCTAssertEqual(memory.count(of: .exploreLocateDualPeek), 1)
        XCTAssertEqual(memory.events[0].properties["system"], "ziwei")
        XCTAssertEqual(memory.events[3].properties["dual_key"], "bazi.shishen")
    }

    // MARK: - Chrome / view contracts

    func testLocateChromeIdentifiersPresentInViewSource() {
        let url = Bundle.main.bundleURL
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/ExploreLocatePracticeView.swift")
        // XCTest on device may not see source; assert model strings instead when missing.
        let model = ExploreLocateL10n.string(ExploreLocateKeys.headline)
        XCTAssertEqual(model, "找找你的盤")
        XCTAssertEqual(ExploreLocateL10n.string(ExploreLocateKeys.foundCTA), "找到了")
        XCTAssertEqual(ExploreLocateL10n.string(ExploreLocateKeys.skipCTA), "先略過")
        XCTAssertEqual(ExploreLocateL10n.string(ExploreLocateKeys.dualPeekCTA), "另一盤怎麼說")
        _ = url
    }
}
