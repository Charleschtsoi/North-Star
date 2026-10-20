import XCTest
@testable import NorthStar

/// NS-78 — Morning finite 「今日已讀」 ritual complete state.
@MainActor
final class MorningRitualCompleteTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!
    private var suite: String!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        suite = "northstar.tests.morningRitualComplete.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
        if let suite {
            defaults?.removePersistentDomain(forName: suite)
        }
        defaults = nil
        suite = nil
    }

    // MARK: - AC: minimal complete condition

    func testCompleteRequiresIdentityInsightAndDoneControl() {
        var condition = MorningRitualCompleteCondition.empty
        XCTAssertFalse(MorningRitualStore.evaluate(condition))

        condition.identityVisible = true
        XCTAssertFalse(MorningRitualStore.evaluate(condition))

        condition.primaryInsightSeen = true
        XCTAssertFalse(MorningRitualStore.evaluate(condition))
        XCTAssertTrue(condition.skimReady)

        condition.usedExplicitDone = true
        XCTAssertTrue(MorningRitualStore.evaluate(condition))
        XCTAssertTrue(condition.canComplete)
    }

    func testCheckInAlsoSatisfiesDoneControl() {
        let condition = MorningRitualCompleteCondition(
            identityVisible: true,
            primaryInsightSeen: true,
            usedCheckIn: true,
            usedExplicitDone: false
        )
        XCTAssertTrue(MorningRitualStore.evaluate(condition))
    }

    // MARK: - AC: local-day scoped; resets after midnight

    func testCompletionIsLocalDayScoped() {
        let calendar = Calendar(identifier: .gregorian)
        var comps = DateComponents(year: 2026, month: 10, day: 20, hour: 9)
        let day1 = calendar.date(from: comps)!
        comps.day = 21
        let day2 = calendar.date(from: comps)!

        let key1 = MorningRitualStore.dayKey(for: day1, calendar: calendar)
        let key2 = MorningRitualStore.dayKey(for: day2, calendar: calendar)
        XCTAssertNotEqual(key1, key2)

        let condition = MorningRitualCompleteCondition(
            identityVisible: true,
            primaryInsightSeen: true,
            usedCheckIn: false,
            usedExplicitDone: true
        )
        XCTAssertTrue(
            MorningRitualStore.markComplete(
                condition: condition,
                on: day1,
                calendar: calendar,
                defaults: defaults
            )
        )
        XCTAssertTrue(MorningRitualStore.isComplete(dayKey: key1, defaults: defaults))
        XCTAssertFalse(MorningRitualStore.isComplete(dayKey: key2, defaults: defaults))
        XCTAssertFalse(
            MorningRitualStore.isComplete(on: day2, calendar: calendar, defaults: defaults)
        )
    }

    // MARK: - AC: bilingual done copy / no streak shame

    func testDoneCopyBilingualAndCalm() {
        XCTAssertTrue(MorningRitualCompleteCopy.doneZh.contains("今日指引已收到"))
        XCTAssertTrue(MorningRitualCompleteCopy.doneZh.contains("去過你的一天吧"))
        XCTAssertTrue(MorningRitualCompleteCopy.doneEn.lowercased().contains("guidance"))
        XCTAssertEqual(MorningRitualCompleteCopy.explicitCTAZh, "今日已讀")

        for banned in MorningRitualStore.bannedUIFragments {
            XCTAssertFalse(MorningRitualCompleteCopy.doneZh.localizedCaseInsensitiveContains(banned))
            XCTAssertFalse(MorningRitualCompleteCopy.doneEn.localizedCaseInsensitiveContains(banned))
            XCTAssertFalse(MorningRitualCompleteCopy.explicitCTAZh.localizedCaseInsensitiveContains(banned))
        }
    }

    func testDailyHomeHasNoStreakChrome() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let daily = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("MorningRitualCompleteFooter"))
        XCTAssertTrue(daily.contains("morningRitualCompleteSection"))
        XCTAssertTrue(daily.contains("trackMorningRitualComplete"))
        XCTAssertFalse(daily.contains("softStreak"))
        XCTAssertFalse(daily.contains("連續回來"))
        XCTAssertFalse(daily.contains("斷簽"))
        XCTAssertFalse(daily.contains("破功"))
        // Offline path: session + store are local UserDefaults (NS-73/74 content still loads).
        XCTAssertTrue(daily.contains("MorningRitualStore.markSessionStarted"))
        XCTAssertTrue(daily.contains("MorningRitualStore.isComplete"))
    }

    func testFooterHasSecondaryNudgeSlotAndInkFade() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let footer = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/MorningRitualCompleteFooter.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(footer.contains("secondaryNudgeTitle"))
        XCTAssertTrue(footer.contains("morningRitual.doneBanner"))
        XCTAssertTrue(footer.contains("easeInOut"))
        XCTAssertTrue(footer.contains("MorningRitualCompleteCopy.doneZh"))
    }

    // MARK: - AC: analytics morning_ritual_complete

    func testAnalyticsMorningRitualComplete() {
        XCTAssertEqual(MorningRitualStore.analyticsEventName, "morning_ritual_complete")
        XCTAssertEqual(AnalyticsEvent.morningRitualComplete.rawValue, "morning_ritual_complete")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningRitualComplete))

        MorningRitualStore.markSessionStarted(
            on: Date(timeIntervalSince1970: 1_000_000),
            defaults: defaults
        )
        let duration = MorningRitualStore.durationSeconds(
            on: Date(timeIntervalSince1970: 1_000_042),
            defaults: defaults
        )
        XCTAssertEqual(duration, 42)

        AnalyticsService.shared.trackMorningRitualComplete(
            durationSec: duration,
            usedExplicitDone: true
        )
        XCTAssertEqual(memory.count(of: .morningRitualComplete), 1)
        XCTAssertEqual(memory.events.first?.properties["duration_sec"], "42")
        XCTAssertEqual(memory.events.first?.properties["used_explicit_done"], "true")
    }

    func testMarkCompleteIdempotentAndRequiresCondition() {
        let incomplete = MorningRitualCompleteCondition(
            identityVisible: true,
            primaryInsightSeen: false,
            usedCheckIn: false,
            usedExplicitDone: true
        )
        XCTAssertFalse(
            MorningRitualStore.markComplete(condition: incomplete, defaults: defaults)
        )

        let ok = MorningRitualCompleteCondition(
            identityVisible: true,
            primaryInsightSeen: true,
            usedCheckIn: false,
            usedExplicitDone: true
        )
        XCTAssertTrue(MorningRitualStore.markComplete(condition: ok, defaults: defaults))
        XCTAssertTrue(MorningRitualStore.markComplete(condition: ok, defaults: defaults))
        XCTAssertTrue(MorningRitualStore.isComplete(defaults: defaults))
    }

    // MARK: - AC: max one secondary nudge

    func testSecondaryNudgeCopyIsQuietSingleOption() {
        XCTAssertFalse(MorningRitualCompleteCopy.secondaryNudgeZh.isEmpty)
        XCTAssertFalse(MorningRitualCompleteCopy.secondaryNudgeEn.isEmpty)
        // Not a feed / FOMO list.
        XCTAssertFalse(MorningRitualCompleteCopy.secondaryNudgeZh.contains("錯過"))
        XCTAssertFalse(MorningRitualCompleteCopy.secondaryNudgeZh.contains("連續"))
    }
}
