import XCTest
@testable import NorthStar

/// NS-77 — Morning cold-open daypart lands on 每日.
@MainActor
final class ColdOpenDaypartTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!
    private let suiteName = "northstar.tests.coldOpenDaypart"

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        // Reset preference to unset → default ON.
        UserDefaults.standard.removeObject(forKey: ColdOpenDaypartPolicy.preferDailyKey)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        defaults.removePersistentDomain(forName: suiteName)
        UserDefaults.standard.removeObject(forKey: ColdOpenDaypartPolicy.preferDailyKey)
        memory = nil
        defaults = nil
    }

    // MARK: - Helpers

    private func date(hour: Int, calendar: Calendar = .current) -> Date {
        var cal = calendar
        cal.timeZone = TimeZone(identifier: "Asia/Hong_Kong")!
        return cal.date(from: DateComponents(year: 2026, month: 10, day: 19, hour: hour, minute: 30))!
    }

    // MARK: - AC: morning window lands on 每日

    func testMorningWindowDefaultsFiveToEleven() {
        XCTAssertEqual(ColdOpenDaypartPolicy.morningStartHour, 5)
        XCTAssertEqual(ColdOpenDaypartPolicy.morningEndHour, 12)
        XCTAssertTrue(ColdOpenDaypartPolicy.isMorningWindow(date: date(hour: 5)))
        XCTAssertTrue(ColdOpenDaypartPolicy.isMorningWindow(date: date(hour: 8)))
        XCTAssertTrue(ColdOpenDaypartPolicy.isMorningWindow(date: date(hour: 11)))
        XCTAssertFalse(ColdOpenDaypartPolicy.isMorningWindow(date: date(hour: 4)))
        XCTAssertFalse(ColdOpenDaypartPolicy.isMorningWindow(date: date(hour: 12)))
        XCTAssertFalse(ColdOpenDaypartPolicy.isMorningWindow(date: date(hour: 20)))
    }

    func testMorningOpenLandsOnDailyWithoutDeepLink() {
        let store = AppNavigationStore(defaults: defaults)
        store.selectedTab = .charts

        let landed = ColdOpenDaypartPolicy.applyIfNeeded(
            to: store,
            date: date(hour: 8),
            preferDaily: true
        )
        XCTAssertTrue(landed)
        XCTAssertEqual(store.selectedTab, .daily)
    }

    // MARK: - AC: outside morning do not override last tab (evening OFF)

    func testOutsideMorningKeepsLastSelectedTab() {
        let store = AppNavigationStore(defaults: defaults)
        store.selectedTab = .explore

        let landed = ColdOpenDaypartPolicy.applyIfNeeded(
            to: store,
            date: date(hour: 15),
            preferDaily: true,
            eveningEnabled: false
        )
        XCTAssertFalse(landed)
        XCTAssertEqual(store.selectedTab, .explore)

        // Evening clock without NS-66 opt-in must not override last tab (NS-77).
        let evening = ColdOpenDaypartPolicy.applyIfNeeded(
            to: store,
            date: date(hour: 21),
            preferDaily: true,
            eveningEnabled: false
        )
        XCTAssertFalse(evening)
        XCTAssertEqual(store.selectedTab, .explore)
    }

    // MARK: - AC (NS-97): evening opt-in lands Daily; deep links still win

    func testEveningWindowDefaultsNineteenToTwentyOne() {
        XCTAssertEqual(ColdOpenDaypartPolicy.eveningStartHour, 19)
        XCTAssertEqual(ColdOpenDaypartPolicy.eveningEndHour, 22)
        XCTAssertTrue(ColdOpenDaypartPolicy.isEveningWindow(date: date(hour: 19)))
        XCTAssertTrue(ColdOpenDaypartPolicy.isEveningWindow(date: date(hour: 21)))
        XCTAssertFalse(ColdOpenDaypartPolicy.isEveningWindow(date: date(hour: 18)))
        XCTAssertFalse(ColdOpenDaypartPolicy.isEveningWindow(date: date(hour: 22)))
    }

    func testEveningOpenLandsOnDailyWhenWindDownEnabled() {
        let store = AppNavigationStore(defaults: defaults)
        store.selectedTab = .explore

        let kind = ColdOpenDaypartPolicy.applyDetailed(
            to: store,
            date: date(hour: 20),
            preferDaily: true,
            eveningEnabled: true
        )
        XCTAssertEqual(kind, .evening)
        XCTAssertEqual(store.selectedTab, .daily)
    }

    func testExternalDestinationWinsOverEveningLand() {
        let store = AppNavigationStore(defaults: defaults)
        store.selectedTab = .charts
        XCTAssertTrue(store.open(url: URL(string: "northstar://tab/profile")!))
        XCTAssertEqual(store.selectedTab, .profile)

        let kind = ColdOpenDaypartPolicy.applyDetailed(
            to: store,
            date: date(hour: 20),
            preferDaily: true,
            eveningEnabled: true
        )
        XCTAssertNil(kind, "Deep-link destination must win over evening daypart")
        XCTAssertEqual(store.selectedTab, .profile)
    }

    func testMorningTakesPrecedenceOverEveningWhenBothEligible() {
        // Hour 8 is morning-only; eveningEnabled should not change morning kind.
        let store = AppNavigationStore(defaults: defaults)
        store.selectedTab = .charts
        let kind = ColdOpenDaypartPolicy.applyDetailed(
            to: store,
            date: date(hour: 8),
            preferDaily: true,
            eveningEnabled: true
        )
        XCTAssertEqual(kind, .morning)
        XCTAssertEqual(store.selectedTab, .daily)
    }

    // MARK: - AC: deep link / widget / notification win

    func testExternalDestinationWinsOverMorningLand() {
        let store = AppNavigationStore(defaults: defaults)
        store.selectedTab = .charts
        XCTAssertTrue(store.open(url: URL(string: "northstar://tab/profile")!))
        XCTAssertEqual(store.selectedTab, .profile)

        let landed = ColdOpenDaypartPolicy.applyIfNeeded(
            to: store,
            date: date(hour: 9),
            preferDaily: true
        )
        XCTAssertFalse(landed, "Deep-link destination must win over daypart default")
        XCTAssertEqual(store.selectedTab, .profile)
    }

    func testWidgetDeepLinkSuppressesMorningLand() {
        let store = AppNavigationStore(defaults: defaults)
        store.selectedTab = .match
        let widgetURL = URL(string: "northstar://tab/daily?from=widget")!
        XCTAssertTrue(store.open(url: widgetURL))
        XCTAssertEqual(store.selectedTab, .daily)

        // Re-apply would otherwise force Daily anyway; assert suppression consumed.
        store.selectedTab = .charts
        store.noteExternalDestination()
        let landed = ColdOpenDaypartPolicy.applyIfNeeded(
            to: store,
            date: date(hour: 7),
            preferDaily: true
        )
        XCTAssertFalse(landed)
        XCTAssertEqual(store.selectedTab, .charts)
    }

    // MARK: - AC: optional setting default ON

    func testPreferDailySettingDefaultsOn() {
        XCTAssertTrue(ColdOpenDaypartPolicy.preferDailyOnMorningOpen)
        XCTAssertTrue(ColdOpenDaypartPolicy.preferDailyOnMorningOpen(defaults: defaults))
        XCTAssertEqual(ColdOpenDaypartPolicy.settingTitleZh, "早晨開啟時先看每日")
        XCTAssertFalse(ColdOpenDaypartPolicy.settingDetailZh.contains("必須"))
        XCTAssertFalse(ColdOpenDaypartPolicy.settingDetailZh.contains("錯過"))
    }

    func testPreferDailyOffKeepsLastTabInMorning() {
        let store = AppNavigationStore(defaults: defaults)
        store.selectedTab = .match

        let landed = ColdOpenDaypartPolicy.applyIfNeeded(
            to: store,
            date: date(hour: 8),
            preferDaily: false
        )
        XCTAssertFalse(landed)
        XCTAssertEqual(store.selectedTab, .match)
    }

    // MARK: - AC: analytics cold_open_landed_daily

    func testAnalyticsColdOpenLandedDaily() {
        XCTAssertEqual(ColdOpenDaypartPolicy.analyticsEventName, "cold_open_landed_daily")
        XCTAssertEqual(AnalyticsEvent.coldOpenLandedDaily.rawValue, "cold_open_landed_daily")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.coldOpenLandedDaily))

        AnalyticsService.shared.trackColdOpenLandedDaily(daypart: "morning", viaNotification: false)
        XCTAssertEqual(memory.count(of: .coldOpenLandedDaily), 1)
        XCTAssertEqual(memory.events.first?.properties["daypart"], "morning")
        XCTAssertEqual(memory.events.first?.properties["via_notification"], "false")
        XCTAssertEqual(memory.events.first?.properties["destination"], "daily")
    }

    func testDaypartNameAlignsWithIdentityGreeting() {
        XCTAssertEqual(ColdOpenDaypartPolicy.daypartName(date: date(hour: 8)), "morning")
        XCTAssertEqual(ColdOpenDaypartPolicy.daypartName(date: date(hour: 14)), "afternoon")
        XCTAssertEqual(ColdOpenDaypartPolicy.daypartName(date: date(hour: 21)), "evening")
    }

    // MARK: - AC: first paint identity + headline (source contract)

    func testDailyHomeFirstViewportHasIdentityAndHeadline() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let daily = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("IdentityGreetingView"))
        XCTAssertTrue(daily.contains("guidance.headline"))
        XCTAssertTrue(daily.contains("hero(guidance)"))

        let rootView = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/RootView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(rootView.contains("applyColdOpenDaypartIfNeeded"))
        XCTAssertTrue(rootView.contains("ColdOpenDaypartPolicy.applyDetailed"))
        XCTAssertTrue(rootView.contains("trackColdOpenLandedDaily"))
        XCTAssertTrue(rootView.contains("trackEveningColdOpen"))

        let profile = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/ProfileView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(profile.contains("profile.morningOpenDaily"))
        XCTAssertTrue(profile.contains("早晨開啟時先看每日"))
    }

    func testLandingTabDecisionTable() {
        let morning = ColdOpenDaypartPolicy.landingTab(
            date: date(hour: 8),
            preferDaily: true,
            eveningEnabled: false,
            hasExternalDestination: false
        )
        XCTAssertEqual(morning?.0, .daily)
        XCTAssertEqual(morning?.1, .morning)

        XCTAssertNil(
            ColdOpenDaypartPolicy.landingTab(
                date: date(hour: 8),
                preferDaily: true,
                eveningEnabled: false,
                hasExternalDestination: true
            )
        )
        XCTAssertNil(
            ColdOpenDaypartPolicy.landingTab(
                date: date(hour: 16),
                preferDaily: true,
                eveningEnabled: false,
                hasExternalDestination: false
            )
        )
        XCTAssertNil(
            ColdOpenDaypartPolicy.landingTab(
                date: date(hour: 8),
                preferDaily: false,
                eveningEnabled: false,
                hasExternalDestination: false
            )
        )

        let evening = ColdOpenDaypartPolicy.landingTab(
            date: date(hour: 20),
            preferDaily: false,
            eveningEnabled: true,
            hasExternalDestination: false
        )
        XCTAssertEqual(evening?.0, .daily)
        XCTAssertEqual(evening?.1, .evening)
    }

    func testEveningColdOpenAnalytics() {
        XCTAssertEqual(ColdOpenDaypartPolicy.eveningAnalyticsEventName, "evening_cold_open")
        XCTAssertEqual(AnalyticsEvent.eveningColdOpen.rawValue, "evening_cold_open")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningColdOpen))

        AnalyticsService.shared.trackEveningColdOpen(daypart: "evening", viaNotification: false)
        XCTAssertEqual(memory.count(of: .eveningColdOpen), 1)
        XCTAssertEqual(memory.events.first?.properties["daypart"], "evening")
        XCTAssertEqual(memory.events.first?.properties["via_notification"], "false")
    }
}
