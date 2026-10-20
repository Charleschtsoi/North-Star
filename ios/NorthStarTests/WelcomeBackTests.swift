import XCTest
@testable import NorthStar

/// NS-65 — Re-engagement kind welcome-back (no shame streaks).
@MainActor
final class WelcomeBackTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!
    private let suiteName = "northstar.tests.welcomeBack"

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        defaults.removePersistentDomain(forName: suiteName)
        memory = nil
        defaults = nil
    }

    // MARK: - AC: quiet period (default N = 2)

    func testQuietPeriodDefaultThresholdTwoDays() {
        XCTAssertEqual(WelcomeBackPolicy.defaultQuietDays, 2)
        XCTAssertFalse(
            WelcomeBackPolicy.isQuietPeriod(
                lastOpenDayKey: "2026-10-10",
                todayKey: "2026-10-11",
                quietDays: 2
            ),
            "1-day gap should not trigger"
        )
        XCTAssertTrue(
            WelcomeBackPolicy.isQuietPeriod(
                lastOpenDayKey: "2026-10-10",
                todayKey: "2026-10-12",
                quietDays: 2
            ),
            "2-day gap should trigger"
        )
        XCTAssertTrue(
            WelcomeBackPolicy.isQuietPeriod(
                lastOpenDayKey: "2026-10-08",
                todayKey: "2026-10-12",
                quietDays: 2
            )
        )
    }

    func testConfigurableQuietDays() {
        XCTAssertFalse(
            WelcomeBackPolicy.isQuietPeriod(
                lastOpenDayKey: "2026-10-10",
                todayKey: "2026-10-12",
                quietDays: 3
            )
        )
        XCTAssertTrue(
            WelcomeBackPolicy.isQuietPeriod(
                lastOpenDayKey: "2026-10-10",
                todayKey: "2026-10-13",
                quietDays: 3
            )
        )
    }

    func testFirstOpenDoesNotShowWelcomeBack() {
        XCTAssertFalse(
            WelcomeBackPolicy.shouldShow(
                lastOpenDayKey: nil,
                todayKey: "2026-10-12",
                alreadyShownForReturnDay: nil
            )
        )
    }

    func testOncePerReturnDay() {
        XCTAssertTrue(
            WelcomeBackPolicy.shouldShow(
                lastOpenDayKey: "2026-10-10",
                todayKey: "2026-10-12",
                alreadyShownForReturnDay: nil
            )
        )
        XCTAssertFalse(
            WelcomeBackPolicy.shouldShow(
                lastOpenDayKey: "2026-10-10",
                todayKey: "2026-10-12",
                alreadyShownForReturnDay: "2026-10-12"
            )
        )
    }

    func testRecordDailyOpenPersistsLocalDayKey() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Hong_Kong")!
        let date = calendar.date(from: DateComponents(year: 2026, month: 10, day: 12))!
        WelcomeBackPolicy.recordDailyOpen(on: date, defaults: defaults, calendar: calendar)
        XCTAssertEqual(WelcomeBackPolicy.lastDailyOpenDay(defaults: defaults), "2026-10-12")
    }

    func testDaysBetweenUsesCalendarDiffNotRawMillis() {
        let gap = WelcomeBackPolicy.daysBetween(
            lastOpenDayKey: "2026-10-10",
            todayKey: "2026-10-12"
        )
        XCTAssertEqual(gap, 2)
    }

    // MARK: - AC: card content — summary + ≤3 highlights; no shame

    func testWelcomeBackContentMaxThreeHighlightsNoShame() {
        let guidance = DailyGuidance(
            headline: "今天先安頓自己，再靠近別人。",
            body: "把節奏放慢一點，讓今天的力氣留在真正重要的事上。",
            focus: "安頓",
            doList: ["散步"],
            dontList: ["硬撐"],
            categories: [],
            invitation: "慢慢來",
            dayMasterLabelZh: "壬水",
            dayPillarLabel: "壬午"
        )
        let content = WelcomeBackCopy.build(
            guidance: guidance,
            quietDays: 2,
            returnDayKey: "2026-10-12"
        )
        XCTAssertEqual(content.todaySummary, guidance.headline)
        XCTAssertLessThanOrEqual(content.highlights.count, WelcomeBackContent.maxHighlights)
        XCTAssertFalse(content.highlights.isEmpty)
        let blob = ([content.todaySummary, content.todayBody ?? ""] + content.highlights)
            .joined(separator: " ")
        XCTAssertFalse(WelcomeBackCopy.containsBannedShame(blob))
        // Soft presence, not missed-day guilt.
        XCTAssertTrue(content.highlights.contains { $0.contains("沒有進度要追") })
    }

    // MARK: - AC: analytics

    func testAnalyticsWelcomeBackShownAndContinue() {
        AnalyticsService.shared.trackWelcomeBackShown(quietDays: 3)
        AnalyticsService.shared.trackWelcomeBackContinue(quietDays: 3)
        XCTAssertEqual(memory.count(of: .welcomeBackShown), 1)
        XCTAssertEqual(memory.count(of: .welcomeBackContinue), 1)
        XCTAssertEqual(memory.events.first?.properties["quiet_days"], "3")
        XCTAssertEqual(memory.events.last?.properties["destination"], "daily")
        XCTAssertEqual(AnalyticsEvent.welcomeBackShown.rawValue, "welcome_back_shown")
        XCTAssertEqual(AnalyticsEvent.welcomeBackContinue.rawValue, "welcome_back_continue")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.welcomeBackShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.welcomeBackContinue))
    }

    // MARK: - AC: wiring / soft streak

    func testRootViewWiresWelcomeBackSheet() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let rootView = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/RootView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(rootView.contains("WelcomeBackSheet"))
        XCTAssertTrue(rootView.contains("evaluateReentry"))
        XCTAssertTrue(rootView.contains("ReentryPolicy.evaluate"))
        XCTAssertTrue(rootView.contains("trackWelcomeBackShown"))
        XCTAssertTrue(rootView.contains("trackWelcomeBackContinue"))
        XCTAssertTrue(rootView.contains("navigation.selectedTab = .daily"))

        let daily = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("WelcomeBackPolicy.recordDailyOpen"))
        XCTAssertFalse(daily.contains("斷簽"))
        XCTAssertFalse(daily.contains("破功"))
        // NS-78 — Daily complete has no streak counter / broken-flame chrome.
        XCTAssertFalse(daily.contains("softStreak"))
        XCTAssertFalse(daily.contains("連續回來"))
        XCTAssertTrue(daily.contains("MorningRitualStore") || daily.contains("morningRitualComplete"))

        let sheet = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/WelcomeBackSheet.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(sheet.contains("welcomeBack.primaryCTA"))
        XCTAssertTrue(sheet.contains("NorthStarPrimaryButtonStyle"))
        XCTAssertFalse(sheet.contains("northStarCinnabar"))
    }
}
