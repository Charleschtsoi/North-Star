import XCTest
@testable import NorthStar

/// NS-68 — Explore 循序命理學堂 progressive personal path.
@MainActor
final class ExplorePathTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defaults = UserDefaults(suiteName: "northstar.tests.explorePath.\(UUID().uuidString)")!
        ExplorePathProgressStore.reset(defaults: defaults)
    }

    override func tearDown() async throws {
        ExplorePathProgressStore.reset(defaults: defaults)
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
        defaults = nil
    }

    // MARK: - AC: Fixed progressive order

    func testFixedModuleOrder() {
        let ids = ExplorePathModuleId.allCases.map(\.rawValue)
        XCTAssertEqual(
            ids,
            ["palace_roles", "major_stars", "day_master_wuxing", "sihua_intro"]
        )
        XCTAssertEqual(ExplorePathModuleId.twelvePalaces.titleZh, "十二宮職掌")
        XCTAssertEqual(ExplorePathModuleId.fourteenStars.titleZh, "十四主星性格")
        XCTAssertEqual(ExplorePathModuleId.dayMasterWuxing.titleZh, "日主與五行")
        XCTAssertEqual(ExplorePathModuleId.sihuaIntro.titleZh, "四化入門")
    }

    // MARK: - AC: My-chart grounding

    func testLessonGroundingUsesChartFacts() {
        let facts = ExploreChartFacts(dayMaster: "壬水", mingGongStars: ["紫微", "天府"])
        let lesson = ExplorePathLibrary.lesson(for: .twelvePalaces, facts: facts)
        XCTAssertTrue(lesson.groundingZh.contains("紫微天府") || lesson.groundingZh.contains("紫微"))
        XCTAssertFalse(lesson.groundingZh.isEmpty)

        let dayMasterLesson = ExplorePathLibrary.lesson(for: .dayMasterWuxing, facts: facts)
        XCTAssertTrue(dayMasterLesson.groundingZh.contains("壬水"))
    }

    // MARK: - AC: 學完了 / no fear tone / bilingual

    func testDoneCTAAndSessionBudget() {
        XCTAssertEqual(
            ExplorePathL10n.string(ExplorePathKeys.doneCTA),
            "學完了"
        )
        XCTAssertEqual(ExplorePathLibrary.sessionMinutesTarget, 3)
        XCTAssertFalse(
            ExplorePathL10n.string(ExplorePathKeys.pathTitle, language: .en).isEmpty
        )
    }

    func testBodiesAvoidBannedTone() {
        for body in ExplorePathLibrary.allLessonBodies() {
            XCTAssertFalse(
                ExplorePathLibrary.containsBannedLanguage(body),
                "banned tone in: \(body.prefix(40))"
            )
        }
    }

    // MARK: - AC: One new unlock per calendar day

    func testOneNewUnlockPerDay() {
        let day1 = "2026-10-15"
        let day2 = "2026-10-16"

        XCTAssertEqual(ExplorePathProgressStore.suggestedModule(defaults: defaults), .twelvePalaces)

        ExplorePathProgressStore.markCompleted(.twelvePalaces, defaults: defaults)
        XCTAssertTrue(ExplorePathProgressStore.syncDailyUnlock(on: day1, defaults: defaults))
        XCTAssertEqual(ExplorePathProgressStore.unlockedThroughIndex(defaults: defaults), 1)
        XCTAssertEqual(ExplorePathProgressStore.suggestedModule(defaults: defaults), .fourteenStars)

        // Completing second module same day must NOT unlock third.
        ExplorePathProgressStore.markCompleted(.fourteenStars, defaults: defaults)
        XCTAssertFalse(ExplorePathProgressStore.syncDailyUnlock(on: day1, defaults: defaults))
        XCTAssertEqual(ExplorePathProgressStore.unlockedThroughIndex(defaults: defaults), 1)
        XCTAssertTrue(ExplorePathProgressStore.isCompleted(.fourteenStars, defaults: defaults))

        // Next calendar day opens the following layer once.
        XCTAssertTrue(ExplorePathProgressStore.syncDailyUnlock(on: day2, defaults: defaults))
        XCTAssertEqual(ExplorePathProgressStore.unlockedThroughIndex(defaults: defaults), 2)
        XCTAssertEqual(
            ExplorePathProgressStore.suggestedModule(defaults: defaults),
            .dayMasterWuxing
        )
        XCTAssertFalse(ExplorePathProgressStore.syncDailyUnlock(on: day2, defaults: defaults))
    }

    func testRereadCompletedAlwaysAllowed() {
        ExplorePathProgressStore.markCompleted(.twelvePalaces, defaults: defaults)
        _ = ExplorePathProgressStore.syncDailyUnlock(on: "2026-10-15", defaults: defaults)
        let rows = ExplorePathProgressStore.rows(defaults: defaults)
        let first = rows.first { $0.id == .twelvePalaces }
        XCTAssertEqual(first?.state, .completed)
        // Locked modules beyond unlock still locked.
        XCTAssertTrue(rows.contains { $0.state == .locked })
    }

    // MARK: - Analytics

    func testAnalyticsHelpers() {
        AnalyticsService.shared.trackExploreLessonOpen(moduleId: "palace_roles")
        AnalyticsService.shared.trackExploreLessonComplete(moduleId: "palace_roles")
        AnalyticsService.shared.trackExploreLessonToChart(moduleId: "palace_roles")
        XCTAssertEqual(memory.count(of: .exploreLessonOpen), 1)
        XCTAssertEqual(memory.count(of: .exploreLessonComplete), 1)
        XCTAssertEqual(memory.count(of: .exploreLessonToChart), 1)
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreLessonOpen))
    }

    // MARK: - Wire smoke

    func testExploreHomeWiresPathCard() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let url = root.appendingPathComponent("NorthStar/Views/ExploreHomeView.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(source.contains("ExplorePathCard"))
        XCTAssertTrue(source.contains("ExploreLessonView"))
        XCTAssertTrue(source.contains("GlossaryAcademyView"))
        XCTAssertTrue(source.contains("trackExploreLessonOpen"))
        XCTAssertTrue(source.contains("學完了") || source.contains("doneCTA"))
    }
}
