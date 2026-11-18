import XCTest
@testable import NorthStar

/// NS-113 — in-app day-bound Daily freshness (midnight / foreground rollover).
@MainActor
final class LocalCalendarDayTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var calendar: Calendar!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        suiteName = "northstar.tests.localday.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
        if let suiteName {
            defaults?.removePersistentDomain(forName: suiteName)
        }
        defaults = nil
        suiteName = nil
        calendar = nil
    }

    // MARK: - AC: day key aligns with NS-110

    func testDayKeyMatchesWidgetCalendarDay() {
        let date = Date(timeIntervalSince1970: 1_731_888_000) // 2024-11-18-ish UTC
        let local = LocalCalendarDayStore.dayKey(for: date, calendar: calendar)
        let widget = WidgetDailyStore.calendarDay(for: date, calendar: calendar)
        XCTAssertEqual(local, widget)
        XCTAssertEqual(local.count, 10)
        XCTAssertTrue(local.contains("-"))
    }

    // MARK: - AC: scenePhase / ensureBound reloads when day differs

    func testEnsureBoundNoopsWhenSameDay() {
        let day = "2026-11-18"
        defaults.set(day, forKey: "northstar.daily.boundDay")
        let now = Self.noon(year: 2026, month: 11, day: 18, calendar: calendar)!
        let store = LocalCalendarDayStore(
            now: now,
            calendar: calendar,
            defaults: defaults
        )
        XCTAssertEqual(store.boundDay, day)
        XCTAssertFalse(store.ensureBound(now: now, trigger: .foreground))
        XCTAssertTrue(memory.events.isEmpty)
    }

    func testForegroundRolloverRebindsAndTracks() {
        defaults.set("2026-11-17", forKey: "northstar.daily.boundDay")
        let yesterday = Self.noon(year: 2026, month: 11, day: 17, calendar: calendar)!
        let store = LocalCalendarDayStore(
            now: yesterday,
            calendar: calendar,
            defaults: defaults
        )
        XCTAssertEqual(store.boundDay, "2026-11-17")

        let today = Self.noon(year: 2026, month: 11, day: 18, calendar: calendar)!
        XCTAssertTrue(store.ensureBound(now: today, trigger: .foreground))
        XCTAssertEqual(store.boundDay, "2026-11-18")
        XCTAssertEqual(store.lastRolloverTrigger, .foreground)
        XCTAssertTrue(store.isAwaitingTodayPayload)

        XCTAssertEqual(memory.events.count, 1)
        XCTAssertEqual(memory.events[0].event, .dailyDayRollover)
        XCTAssertEqual(memory.events[0].properties["trigger"], "foreground")
        XCTAssertEqual(memory.events[0].properties["day_key"], "2026-11-18")
    }

    func testCalendarDayChangedTrigger() {
        defaults.set("2026-11-17", forKey: "northstar.daily.boundDay")
        let store = LocalCalendarDayStore(
            now: Self.noon(year: 2026, month: 11, day: 17, calendar: calendar)!,
            calendar: calendar,
            defaults: defaults
        )
        let today = Self.noon(year: 2026, month: 11, day: 18, calendar: calendar)!
        XCTAssertTrue(store.ensureBound(now: today, trigger: .calendarDayChanged))
        XCTAssertEqual(store.lastRolloverTrigger, .calendarDayChanged)
        XCTAssertEqual(memory.events[0].properties["trigger"], "calendar_day_changed")
    }

    func testColdOpenTrigger() {
        defaults.set("2026-11-17", forKey: "northstar.daily.boundDay")
        let store = LocalCalendarDayStore(
            now: Self.noon(year: 2026, month: 11, day: 17, calendar: calendar)!,
            calendar: calendar,
            defaults: defaults
        )
        let today = Self.noon(year: 2026, month: 11, day: 18, calendar: calendar)!
        XCTAssertTrue(store.ensureBound(now: today, trigger: .coldOpen))
        XCTAssertEqual(memory.events[0].properties["trigger"], "cold_open")
    }

    // MARK: - AC: new day ⇒ unread path (day-keyed stores)

    func testNewDayDoesNotCarryYesterdayRitualComplete() {
        let cal = calendar!
        let day1 = Self.noon(year: 2026, month: 11, day: 17, calendar: cal)!
        let day2 = Self.noon(year: 2026, month: 11, day: 18, calendar: cal)!
        let key1 = MorningRitualStore.dayKey(for: day1, calendar: cal)
        let key2 = MorningRitualStore.dayKey(for: day2, calendar: cal)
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
                calendar: cal,
                defaults: defaults
            )
        )
        XCTAssertTrue(MorningRitualStore.isComplete(dayKey: key1, defaults: defaults))
        XCTAssertFalse(MorningRitualStore.isComplete(dayKey: key2, defaults: defaults))

        // Micro-intent chosen yesterday must not present as pending carry-over logic for today.
        let candidate = MorningMicroIntentCandidate(
            id: "opt.test",
            phraseZh: "先把一件小事做完",
            displayZh: "今天可選：先把一件小事做完",
            displayEn: "Optional today: finish one small thing"
        )
        _ = MorningMicroIntentStore.markChosen(
            phrase: candidate.phraseZh,
            on: day1,
            calendar: cal,
            defaults: defaults
        )
        XCTAssertEqual(
            MorningMicroIntentStore.outcome(dayKey: key1, defaults: defaults),
            .chosen
        )
        XCTAssertEqual(
            MorningMicroIntentStore.outcome(dayKey: key2, defaults: defaults),
            .pending
        )
        XCTAssertTrue(
            MorningMicroIntentStore.shouldPresent(
                ritualComplete: false,
                candidate: candidate,
                dayKey: key2,
                defaults: defaults
            )
        )
    }

    // MARK: - AC: deep-link day resolution

    func testUndatedOpenMeansBoundToday() {
        XCTAssertEqual(
            LocalCalendarDayStore.resolveDisplayDayKey(
                explicitDeepLinkDay: nil,
                boundDay: "2026-11-18"
            ),
            "2026-11-18"
        )
        XCTAssertEqual(
            LocalCalendarDayStore.resolveDisplayDayKey(
                explicitDeepLinkDay: "  ",
                boundDay: "2026-11-18"
            ),
            "2026-11-18"
        )
    }

    func testExplicitDatedDeepLinkWinsForDestination() {
        XCTAssertEqual(
            LocalCalendarDayStore.resolveDisplayDayKey(
                explicitDeepLinkDay: "2026-11-17",
                boundDay: "2026-11-18"
            ),
            "2026-11-17"
        )
    }

    // MARK: - AC: stale lead + skeleton gate

    func testStaleLeadDetection() {
        XCTAssertTrue(
            LocalCalendarDayStore.isStaleLead(boundDay: "2026-11-18", leadDayKey: "2026-11-17")
        )
        XCTAssertFalse(
            LocalCalendarDayStore.isStaleLead(boundDay: "2026-11-18", leadDayKey: "2026-11-18")
        )
        XCTAssertFalse(
            LocalCalendarDayStore.isStaleLead(boundDay: "2026-11-18", leadDayKey: nil)
        )
    }

    func testMarkTodayPayloadReadyClearsSkeletonGate() {
        defaults.set("2026-11-17", forKey: "northstar.daily.boundDay")
        let store = LocalCalendarDayStore(
            now: Self.noon(year: 2026, month: 11, day: 17, calendar: calendar)!,
            calendar: calendar,
            defaults: defaults
        )
        _ = store.ensureBound(
            now: Self.noon(year: 2026, month: 11, day: 18, calendar: calendar)!,
            trigger: .foreground,
            trackAnalytics: false
        )
        XCTAssertTrue(store.isAwaitingTodayPayload)
        store.markTodayPayloadReady()
        XCTAssertFalse(store.isAwaitingTodayPayload)
    }

    // MARK: - AC: analytics outside coreFunnel + no fear chrome

    func testAnalyticsOutsideCoreFunnel() {
        XCTAssertEqual(LocalCalendarDayStore.analyticsEventName, "daily_day_rollover")
        XCTAssertEqual(AnalyticsEvent.dailyDayRollover.rawValue, "daily_day_rollover")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyDayRollover))

        AnalyticsService.shared.trackDailyDayRollover(
            trigger: "cold_open",
            dayKey: "2026-11-18"
        )
        XCTAssertEqual(memory.events.last?.event, .dailyDayRollover)
        XCTAssertEqual(memory.events.last?.properties["trigger"], "cold_open")
    }

    func testNoMissedYesterdayFearCopy() {
        for banned in LocalCalendarDayStore.bannedUIFragments {
            XCTAssertFalse(banned.isEmpty)
        }
        XCTAssertTrue(LocalCalendarDayStore.bannedUIFragments.contains("錯過昨天"))
        XCTAssertTrue(LocalCalendarDayStore.bannedUIFragments.contains("you missed"))
        XCTAssertTrue(LocalCalendarDayStore.bannedUIFragments.contains("Live Activities"))

        // Source contracts — RootView + DailyHomeView wire day bind without guilt banners.
        let root = RepoSmoke.read("ios/NorthStar/Views/RootView.swift")
        XCTAssertTrue(root.contains("ensureLocalCalendarDayBound"))
        XCTAssertTrue(root.contains("NSCalendarDayChanged"))
        XCTAssertTrue(root.contains("significantTimeChangeNotification"))
        XCTAssertFalse(root.contains("錯過昨天"))

        let daily = RepoSmoke.read("ios/NorthStar/Views/DailyHomeView.swift")
        XCTAssertTrue(daily.contains("applyDayRolloverRefresh"))
        XCTAssertTrue(daily.contains("localCalendarDay.boundDay"))
        XCTAssertTrue(daily.contains("isAwaitingTodayPayload"))
        XCTAssertFalse(daily.contains("錯過昨天"))
        XCTAssertFalse(daily.contains("you missed yesterday"))
    }

    // MARK: - Helpers

    private static func noon(
        year: Int,
        month: Int,
        day: Int,
        calendar: Calendar
    ) -> Date? {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = 12
        return calendar.date(from: comps)
    }
}

/// Tiny file reader for XCTest source contracts (macOS).
private enum RepoSmoke {
    static func read(_ relative: String) -> String {
        let thisFile = URL(fileURLWithPath: #filePath)
        // ios/NorthStarTests/ → repo root
        let root = thisFile
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let url = root.appendingPathComponent(relative)
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }
}
