import XCTest
@testable import NorthStar

/// NS-106 — Explore mid-lesson 「接著上次」 one-tap resume.
@MainActor
final class ExploreLessonResumeTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defaults = UserDefaults(suiteName: "northstar.tests.exploreResume.\(UUID().uuidString)")!
        ExplorePathProgressStore.reset(defaults: defaults)
        ExploreLandingDismissStore.reset(defaults: defaults)
        ExploreLessonResumeStore.reset(defaults: defaults)
    }

    override func tearDown() async throws {
        ExplorePathProgressStore.reset(defaults: defaults)
        ExploreLandingDismissStore.reset(defaults: defaults)
        ExploreLessonResumeStore.reset(defaults: defaults)
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
        defaults = nil
    }

    // MARK: - AC: Persist lesson id + step (+ scroll)

    func testPersistInProgressLessonIdStepAndScroll() {
        XCTAssertFalse(ExploreLessonResumeStore.hasInProgress(defaults: defaults))
        ExploreLessonResumeStore.save(
            moduleId: .fourteenStars,
            stepIndex: 1,
            scrollOffset: 120,
            defaults: defaults
        )
        let cursor = ExploreLessonResumeStore.cursor(defaults: defaults)
        XCTAssertEqual(cursor?.lessonId, ExplorePathModuleId.fourteenStars.rawValue)
        XCTAssertEqual(cursor?.stepIndex, 1)
        XCTAssertEqual(cursor?.scrollOffset, 120)
        XCTAssertEqual(cursor?.moduleId, .fourteenStars)
    }

    func testStepIndexIsClamped() {
        ExploreLessonResumeStore.save(
            moduleId: .sihuaIntro,
            stepIndex: 99,
            scrollOffset: -5,
            defaults: defaults
        )
        let cursor = ExploreLessonResumeStore.cursor(defaults: defaults)
        XCTAssertEqual(cursor?.stepIndex, ExploreLessonStep.maxIndex)
        XCTAssertEqual(cursor?.scrollOffset, 0)
    }

    // MARK: - AC: Landing primary 「接著上次」 / secondary 「從頭再看」

    func testLandingPrefersResumeCTAWhenInProgressExists() {
        ExploreLessonResumeStore.save(
            moduleId: .dayMasterWuxing,
            stepIndex: 2,
            defaults: defaults
        )
        let content = ExploreLandingBuilder.make(identity: nil, defaults: defaults)
        XCTAssertTrue(content.showsResume)
        XCTAssertEqual(content.primaryCTAZh, "接著上次")
        XCTAssertEqual(content.primaryCTAEn, "Continue")
        XCTAssertEqual(content.secondaryCTAZh, "從頭再看")
        XCTAssertEqual(content.secondaryCTAEn, "Start over")
        XCTAssertEqual(content.suggestedModuleId, .dayMasterWuxing)
        XCTAssertEqual(content.resumeCursor?.stepIndex, 2)
        XCTAssertEqual(content.discardCTAZh, "不繼續了")
        XCTAssertTrue(ExploreLessonResumeStore.isCopySafe(content.supportingZh))
        XCTAssertTrue(ExploreLessonResumeStore.isCopySafe(content.headlineZh))
    }

    func testRestartResetsStepToZeroForThatModuleOnly() {
        ExploreLessonResumeStore.save(
            moduleId: .twelvePalaces,
            stepIndex: 2,
            scrollOffset: 80,
            defaults: defaults
        )
        ExploreLessonResumeStore.resetStepToStart(moduleId: .twelvePalaces, defaults: defaults)
        let cursor = ExploreLessonResumeStore.cursor(defaults: defaults)
        XCTAssertEqual(cursor?.moduleId, .twelvePalaces)
        XCTAssertEqual(cursor?.stepIndex, 0)
        XCTAssertEqual(cursor?.scrollOffset, 0)
    }

    // MARK: - AC: Cleared on complete or discard

    func testClearedOnCompleteAndDiscard() {
        ExploreLessonResumeStore.save(moduleId: .fourteenStars, stepIndex: 1, defaults: defaults)
        ExploreLessonResumeStore.clear(defaults: defaults)
        XCTAssertNil(ExploreLessonResumeStore.cursor(defaults: defaults))

        ExploreLessonResumeStore.save(moduleId: .fourteenStars, stepIndex: 1, defaults: defaults)
        ExploreLessonResumeStore.discard(defaults: defaults)
        XCTAssertFalse(ExploreLessonResumeStore.hasInProgress(defaults: defaults))
    }

    // MARK: - AC: Max one in-progress pointer

    func testMaxOneInProgressPointerLatestWins() {
        ExploreLessonResumeStore.save(moduleId: .twelvePalaces, stepIndex: 1, defaults: defaults)
        ExploreLessonResumeStore.save(moduleId: .sihuaIntro, stepIndex: 2, defaults: defaults)
        let cursor = ExploreLessonResumeStore.cursor(defaults: defaults)
        XCTAssertEqual(cursor?.moduleId, .sihuaIntro)
        XCTAssertEqual(cursor?.stepIndex, 2)
        // Still a single pointer — not a queue.
        XCTAssertEqual(
            [ExploreLessonResumeStore.cursor(defaults: defaults)?.lessonId].compactMap { $0 }.count,
            1
        )
    }

    // MARK: - AC: No guilt / paywall / XP chrome

    func testBannedGuiltAndCasinoCopy() {
        for fragment in ExploreLessonResumeStore.bannedFragments {
            XCTAssertFalse(
                ExploreLessonResumeL10n.string(ExploreLessonResumeKeys.supporting).contains(fragment)
            )
            XCTAssertFalse(
                ExploreLessonResumeL10n.string(ExploreLessonResumeKeys.primaryCTA).contains(fragment)
            )
        }
        XCTAssertFalse(
            ExploreLessonResumeL10n.string(ExploreLessonResumeKeys.supporting).contains("你還有 3 課未完成")
        )
        for key in ExploreLessonResumeKeys.all {
            let zh = ExploreLessonResumeL10n.string(key, language: .zhHant)
            let en = ExploreLessonResumeL10n.string(key, language: .en)
            XCTAssertFalse(zh.isEmpty)
            XCTAssertFalse(en.isEmpty)
            XCTAssertTrue(ExploreLessonResumeStore.isCopySafe(zh))
            XCTAssertTrue(ExploreLessonResumeStore.isCopySafe(en))
        }
    }

    // MARK: - AC: Analytics outside coreFunnel

    func testAnalyticsEventsOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.exploreResumeShown.rawValue, "explore_resume_shown")
        XCTAssertEqual(AnalyticsEvent.exploreResumeTap.rawValue, "explore_resume_tap")
        XCTAssertEqual(AnalyticsEvent.exploreRestartTap.rawValue, "explore_restart_tap")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreResumeShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreResumeTap))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreRestartTap))

        AnalyticsService.shared.trackExploreResumeShown(moduleId: "palace_roles", stepIndex: 1)
        AnalyticsService.shared.trackExploreResumeTap(moduleId: "palace_roles")
        AnalyticsService.shared.trackExploreRestartTap(moduleId: "palace_roles")
        XCTAssertEqual(memory.count(of: .exploreResumeShown), 1)
        XCTAssertEqual(memory.count(of: .exploreResumeTap), 1)
        XCTAssertEqual(memory.count(of: .exploreRestartTap), 1)
        XCTAssertEqual(memory.events[0].properties["step_index"], "1")
        XCTAssertEqual(memory.events[1].properties["action"], "resume")
        XCTAssertEqual(memory.events[2].properties["action"], "restart")
    }

    // MARK: - Path-progress still hosts resume

    func testPathProgressHostsResumeCTA() {
        ExplorePathProgressStore.markCompleted(.twelvePalaces, defaults: defaults)
        ExploreLessonResumeStore.save(
            moduleId: .fourteenStars,
            stepIndex: 1,
            defaults: defaults
        )
        XCTAssertEqual(ExploreLandingBuilder.variant(defaults: defaults), .pathProgress)
        let content = ExploreLandingBuilder.make(identity: nil, defaults: defaults)
        XCTAssertEqual(content.variant, .pathProgress)
        XCTAssertTrue(content.showsResume)
        XCTAssertEqual(content.primaryCTAZh, "接著上次")
    }
}
