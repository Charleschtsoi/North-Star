import XCTest
@testable import NorthStar

/// NS-94 — Explore first-open 「從你的盤開始」 anti-feed landing.
@MainActor
final class ExploreLandingTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defaults = UserDefaults(suiteName: "northstar.tests.exploreLanding.\(UUID().uuidString)")!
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

    // MARK: - AC: First-run dedicated landing

    func testFirstRunVariantWhenNoLessonsCompleted() {
        XCTAssertEqual(ExploreLandingBuilder.lessonsCompleted(defaults: defaults), 0)
        XCTAssertEqual(ExploreLandingBuilder.variant(defaults: defaults), .firstRun)

        let identity = DualIdentitySummary(
            dayMaster: "壬水",
            mingGongStars: ["紫微", "天府"],
            summary: "壬水 · 紫微天府",
            hasMingGongStars: true,
            birthFingerprint: nil
        )
        let content = ExploreLandingBuilder.make(
            identity: identity,
            defaults: defaults
        )
        XCTAssertEqual(content.variant, .firstRun)
        XCTAssertEqual(content.identityZh, "壬水 · 紫微天府")
        XCTAssertEqual(content.headlineZh, "從你的盤開始")
        XCTAssertEqual(content.headlineEn, "Start from your chart")
        XCTAssertFalse(content.supportingZh.isEmpty)
        XCTAssertEqual(content.primaryCTAZh, "學這一小步")
        XCTAssertEqual(content.primaryCTAEn, "Start this step")
        XCTAssertEqual(content.secondaryCTAZh, "稍後再說")
        XCTAssertEqual(content.suggestedModuleId, .twelvePalaces)
    }

    // MARK: - AC: Dismiss → calm stub (no streak / guilt)

    func testDismissGoesToCalmStubWithoutGuiltCopy() {
        ExploreLandingDismissStore.markDismissed(defaults: defaults)
        XCTAssertEqual(ExploreLandingBuilder.variant(defaults: defaults), .dismissedStub)

        let content = ExploreLandingBuilder.make(identity: nil, defaults: defaults)
        XCTAssertEqual(content.variant, .dismissedStub)
        XCTAssertEqual(content.headlineZh, "探索還在")
        XCTAssertNil(content.secondaryCTAZh)
        XCTAssertTrue(ExploreLandingBuilder.isCopySafe(content.supportingZh))
        XCTAssertFalse(content.supportingZh.contains("連續打卡"))
        XCTAssertFalse(content.supportingZh.contains("未讀"))
    }

    // MARK: - AC: Populated path progress after first complete

    func testPathProgressAfterFirstCompleteWithOneSuggestionPerDay() {
        ExplorePathProgressStore.markCompleted(.twelvePalaces, defaults: defaults)
        XCTAssertEqual(ExploreLandingBuilder.lessonsCompleted(defaults: defaults), 1)
        XCTAssertEqual(ExploreLandingBuilder.variant(defaults: defaults), .pathProgress)

        let day1 = "2026-10-30"
        _ = ExplorePathProgressStore.syncDailyUnlock(on: day1, defaults: defaults)
        let rows = ExplorePathProgressStore.rows(on: day1, defaults: defaults)
        XCTAssertEqual(rows.filter { $0.state == .suggested }.count, 1)
        XCTAssertTrue(rows.contains { $0.id == .twelvePalaces && $0.state == .completed })

        let content = ExploreLandingBuilder.make(identity: nil, defaults: defaults)
        XCTAssertEqual(content.variant, .pathProgress)
        XCTAssertEqual(content.suggestedModuleId, .fourteenStars)
    }

    // MARK: - AC: Tone / banned surfaces

    func testLandingCopyBansFeedFomoAndMarketplace() {
        let content = ExploreLandingBuilder.make(identity: nil, defaults: defaults)
        for text in [
            content.headlineZh, content.supportingZh,
            content.primaryCTAZh, content.secondaryCTAZh ?? "",
            content.headlineEn, content.supportingEn,
        ] {
            XCTAssertTrue(
                ExploreLandingBuilder.isCopySafe(text),
                "Unsafe landing copy: \(text)"
            )
        }
        for fragment in ["別人學了", "排行榜", "開運商品", "連續打卡"] {
            XCTAssertTrue(ExploreLandingBuilder.bannedFragments.contains(fragment))
        }
        XCTAssertTrue(
            ExploreLandingBuilder.bannedHeroSurfaces.contains("infinite_feed")
        )
        XCTAssertTrue(
            ExploreLandingBuilder.bannedHeroSurfaces.contains("casino_progress_ring")
        )
    }

    // MARK: - AC: Analytics outside coreFunnel

    func testAnalyticsEventsOutsideCoreFunnel() {
        AnalyticsService.shared.trackExploreFirstOpen(identity: "壬水 · 紫微天府")
        AnalyticsService.shared.trackExploreLandingCTA(moduleId: "palace_roles")
        AnalyticsService.shared.trackExploreLandingDismiss()

        let names = memory.events.map(\.name)
        XCTAssertTrue(names.contains("explore_first_open"))
        XCTAssertTrue(names.contains("explore_landing_cta"))
        XCTAssertTrue(names.contains("explore_landing_dismiss"))

        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreFirstOpen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreLandingCta))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreLandingDismiss))
    }

    // MARK: - Home wiring

    func testExploreHomeWiresLandingGateAndNoFeedHero() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/ExploreHomeView.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("ExploreLandingView"))
        XCTAssertTrue(source.contains("ExploreLandingBuilder.variant"))
        XCTAssertTrue(source.contains("trackExploreFirstOpen"))
        XCTAssertTrue(source.contains("trackExploreLandingCTA"))
        XCTAssertTrue(source.contains("trackExploreLandingDismiss"))
        XCTAssertTrue(source.contains("openSuggestedLandingStep"))
        XCTAssertFalse(source.contains("trending"))
        XCTAssertFalse(source.contains("leaderboard"))
        XCTAssertFalse(source.contains("ProgressView"))
    }

    func testLandingViewAccessibilityIds() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/ExploreLandingView.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("explore.landing"))
        XCTAssertTrue(source.contains("explore.landing.identity"))
        XCTAssertTrue(source.contains("explore.landing.headline"))
        XCTAssertTrue(source.contains("explore.landing.primary"))
        XCTAssertTrue(source.contains("explore.landing.secondary"))
        XCTAssertFalse(source.contains("ProgressView"))
        XCTAssertFalse(source.contains("Circle().trim"))
    }
}
