import XCTest
@testable import NorthStar

/// NS-121 — Explore post-lesson 「下一個好奇」 adjacent-concept nudge.
@MainActor
final class ExploreNextCuriosityTests: XCTestCase {

    private var defaults: UserDefaults!
    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: "NS121.ExploreNextCuriosity.\(UUID().uuidString)")!
        ExploreNextCuriosityStore.reset(defaults: defaults)
        ExplorePathProgressStore.reset(defaults: defaults)
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        ExploreNextCuriosityStore.reset(defaults: defaults)
        ExplorePathProgressStore.reset(defaults: defaults)
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
        defaults = nil
    }

    // MARK: - AC: After 「學完了」, show one adjacent / farewell card

    func testBuilderProducesAdjacentAfterPalaceWithMingStars() {
        let facts = ExploreChartFacts(dayMaster: "壬水", mingGongStars: ["紫微", "天府"])
        let nudge = ExploreNextCuriosityBuilder.make(after: .twelvePalaces, facts: facts)
        XCTAssertEqual(nudge.kind, .adjacent)
        XCTAssertEqual(nudge.nextLessonId, .fourteenStars)
        XCTAssertEqual(nudge.placementKey, "ming_gong")
        XCTAssertTrue(nudge.teaserZh.contains("命宮"))
        XCTAssertTrue(nudge.teaserZh.contains("紫微"))
        XCTAssertEqual(nudge.ctaZh, "明天來看看")
        XCTAssertTrue(nudge.offersBookmark)
    }

    func testBuilderProducesMonthPillarBridgeAfterDayMaster() {
        let facts = ExploreChartFacts(
            dayMaster: "壬水",
            mingGongStars: ["紫微"],
            monthPillar: "甲寅"
        )
        let nudge = ExploreNextCuriosityBuilder.make(after: .dayMasterWuxing, facts: facts)
        XCTAssertEqual(nudge.kind, .adjacent)
        XCTAssertEqual(nudge.nextLessonId, .sihuaIntro)
        XCTAssertEqual(nudge.placementKey, "month_pillar")
        XCTAssertTrue(nudge.teaserZh.contains("月柱"))
        XCTAssertTrue(nudge.teaserZh.contains("甲寅"))
        XCTAssertEqual(
            ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.headline, language: .zhHant),
            "下一個好奇"
        )
    }

    // MARK: - AC: Farewell when no distinctive placement / path complete

    func testFarewellWhenNoMingStarsAfterPalace() {
        let facts = ExploreChartFacts(dayMaster: "", mingGongStars: [])
        let nudge = ExploreNextCuriosityBuilder.make(after: .twelvePalaces, facts: facts)
        XCTAssertEqual(nudge.kind, .farewell)
        XCTAssertFalse(nudge.offersBookmark)
        XCTAssertTrue(nudge.teaserZh.contains("明天見"))
        XCTAssertEqual(nudge.ctaZh, "明天見")
    }

    func testFarewellAfterFinalLesson() {
        let facts = ExploreChartFacts(dayMaster: "壬水", mingGongStars: ["紫微"])
        let nudge = ExploreNextCuriosityBuilder.make(after: .sihuaIntro, facts: facts)
        XCTAssertEqual(nudge.kind, .farewell)
        XCTAssertNil(nudge.nextLessonId)
        XCTAssertTrue(nudge.teaserZh.contains("明天見"))
    }

    // MARK: - AC: Bookmark tomorrow; never auto-start; max one

    func testBookmarkWritesSinglePointerNoQueue() {
        ExploreNextCuriosityStore.bookmark(.dayMasterWuxing, defaults: defaults)
        XCTAssertEqual(
            ExploreNextCuriosityStore.bookmarkedModuleId(defaults: defaults),
            .dayMasterWuxing
        )
        ExploreNextCuriosityStore.bookmark(.sihuaIntro, defaults: defaults)
        XCTAssertEqual(
            ExploreNextCuriosityStore.bookmarkedModuleId(defaults: defaults),
            .sihuaIntro
        )
        // Still a single key — not an array queue.
        XCTAssertEqual(
            defaults.string(forKey: ExploreNextCuriosityStore.bookmarkKey),
            ExplorePathModuleId.sihuaIntro.rawValue
        )
    }

    func testResolveGateMaxOneNudgePerLesson() {
        XCTAssertFalse(ExploreNextCuriosityStore.wasResolved(.fourteenStars, defaults: defaults))
        ExploreNextCuriosityStore.markResolved(.fourteenStars, defaults: defaults)
        XCTAssertTrue(ExploreNextCuriosityStore.wasResolved(.fourteenStars, defaults: defaults))
        // Second lesson independent.
        XCTAssertFalse(ExploreNextCuriosityStore.wasResolved(.dayMasterWuxing, defaults: defaults))
    }

    func testSuggestedModulePrefersBookmarkWhenUnlocked() {
        // Unlock entire path; without bookmark, suggested would be first incomplete (十二宮).
        defaults.set(3, forKey: "northstar.explorePath.unlockedThrough")
        XCTAssertEqual(
            ExplorePathProgressStore.suggestedModule(defaults: defaults),
            .twelvePalaces
        )
        ExploreNextCuriosityStore.bookmark(.sihuaIntro, defaults: defaults)
        XCTAssertEqual(
            ExplorePathProgressStore.suggestedModule(defaults: defaults),
            .sihuaIntro
        )
    }

    func testClearBookmarkWhenBookmarkedLessonCompleted() {
        ExploreNextCuriosityStore.bookmark(.sihuaIntro, defaults: defaults)
        ExploreNextCuriosityStore.clearBookmarkIfCompleted(.fourteenStars, defaults: defaults)
        XCTAssertEqual(
            ExploreNextCuriosityStore.bookmarkedModuleId(defaults: defaults),
            .sihuaIntro
        )
        ExploreNextCuriosityStore.clearBookmarkIfCompleted(.sihuaIntro, defaults: defaults)
        XCTAssertNil(ExploreNextCuriosityStore.bookmarkedModuleId(defaults: defaults))
    }

    // MARK: - AC: No XP / streak / FOMO / guilt language; 繁中 primary

    func testCopyBannedFragmentsAndTraditionalChinesePrimary() {
        XCTAssertEqual(
            ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.headline),
            "下一個好奇"
        )
        XCTAssertEqual(
            ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.dismiss),
            "先這樣就好"
        )
        let facts = ExploreChartFacts(
            dayMaster: "壬水",
            mingGongStars: ["紫微"],
            monthPillar: "甲寅"
        )
        for id in ExplorePathModuleId.allCases {
            let nudge = ExploreNextCuriosityBuilder.make(after: id, facts: facts)
            XCTAssertTrue(ExploreNextCuriosityCopy.isSafe(nudge.teaserZh), nudge.teaserZh)
            XCTAssertTrue(ExploreNextCuriosityCopy.isSafe(nudge.teaserEn), nudge.teaserEn)
            XCTAssertTrue(ExploreNextCuriosityCopy.isSafe(nudge.ctaZh), nudge.ctaZh)
        }
        for fragment in ExploreNextCuriosityCopy.bannedFragments {
            XCTAssertFalse(
                ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.headline).contains(fragment)
            )
        }
    }

    func testNextModulePathOrder() {
        XCTAssertEqual(
            ExploreNextCuriosityBuilder.nextModule(after: .twelvePalaces),
            .fourteenStars
        )
        XCTAssertEqual(
            ExploreNextCuriosityBuilder.nextModule(after: .fourteenStars),
            .dayMasterWuxing
        )
        XCTAssertEqual(
            ExploreNextCuriosityBuilder.nextModule(after: .dayMasterWuxing),
            .sihuaIntro
        )
        XCTAssertNil(ExploreNextCuriosityBuilder.nextModule(after: .sihuaIntro))
    }

    // MARK: - Analytics outside coreFunnel

    func testCuriosityAnalyticsHelpers() {
        AnalyticsService.shared.trackExploreCuriosityShown(
            moduleId: "day_master_wuxing",
            kind: "adjacent",
            nextModuleId: "sihua_intro",
            placementKey: "month_pillar"
        )
        AnalyticsService.shared.trackExploreCuriosityBookmark(
            moduleId: "day_master_wuxing",
            nextModuleId: "sihua_intro",
            placementKey: "month_pillar"
        )
        AnalyticsService.shared.trackExploreCuriosityDismiss(
            moduleId: "day_master_wuxing",
            kind: "farewell"
        )
        XCTAssertEqual(memory.count(of: .exploreCuriosityShown), 1)
        XCTAssertEqual(memory.count(of: .exploreCuriosityBookmark), 1)
        XCTAssertEqual(memory.count(of: .exploreCuriosityDismiss), 1)
        XCTAssertEqual(memory.events[0].properties["placement_key"], "month_pillar")
        XCTAssertEqual(memory.events[1].properties["action"], "bookmark")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreCuriosityShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreCuriosityBookmark))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreCuriosityDismiss))
    }
}
