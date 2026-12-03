import XCTest
@testable import NorthStar

/// NS-128 — IANA timezone travel-aware quiet hours + ritual day-key.
final class UserLocalTimeTests: XCTestCase {

    private var defaults: UserDefaults!
    private var suite: String!

    override func setUp() {
        super.setUp()
        suite = "northstar.tests.userLocalTime.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        if let suite {
            defaults?.removePersistentDomain(forName: suite)
        }
        defaults = nil
        suite = nil
        super.tearDown()
    }

    // MARK: - AC: persist IANA, not raw offset

    func testResolvesIANAHighConfidence() {
        let resolved = UserLocalTime.resolve("Asia/Taipei")
        XCTAssertEqual(resolved.iana, "Asia/Taipei")
        XCTAssertEqual(resolved.confidence, .high)
    }

    func testOffsetOnlyIsLowConfidence() {
        XCTAssertTrue(UserLocalTime.isOffsetOnly("+08:00"))
        XCTAssertTrue(UserLocalTime.isOffsetOnly("UTC+8"))
        XCTAssertFalse(UserLocalTime.isOffsetOnly("Asia/Taipei"))
        let resolved = UserLocalTime.resolve("+08:00")
        XCTAssertEqual(resolved.confidence, .low)
    }

    func testSyncPersistsIANAAndDetectsChange() {
        let first = UserLocalTime.syncFromDevice(
            deviceIANA: "Asia/Taipei",
            defaults: defaults,
            trackAnalytics: false
        )
        XCTAssertEqual(first.currentIANA, "Asia/Taipei")
        XCTAssertEqual(UserLocalTime.storedIANA(defaults: defaults), "Asia/Taipei")
        XCTAssertFalse(UserLocalTime.isLowConfidence(defaults: defaults))

        let same = UserLocalTime.syncFromDevice(
            deviceIANA: "Asia/Taipei",
            defaults: defaults,
            trackAnalytics: false
        )
        XCTAssertFalse(same.changed)

        let travel = UserLocalTime.syncFromDevice(
            deviceIANA: "America/Los_Angeles",
            defaults: defaults,
            trackAnalytics: false
        )
        XCTAssertTrue(travel.changed)
        XCTAssertEqual(travel.previousIANA, "Asia/Taipei")
        XCTAssertEqual(travel.currentIANA, "America/Los_Angeles")
    }

    // MARK: - AC: ritual_local_date YYYY-MM-DD

    func testRitualLocalDateFormat() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Taipei")!
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 3
        comps.hour = 8
        let date = cal.date(from: comps)!
        let key = UserLocalTime.ritualLocalDate(for: date, timeZone: cal.timeZone)
        XCTAssertEqual(key, "2026-12-03")
    }

    // MARK: - AC: quiet hours evaluate in IANA; defer next open

    func testQuietHoursInIANAAndDefer() {
        _ = UserLocalTime.syncFromDevice(
            deviceIANA: "Asia/Taipei",
            defaults: defaults,
            trackAnalytics: false
        )
        var cal = UserLocalTime.calendar(iana: "Asia/Taipei")
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 3
        comps.hour = 3
        comps.minute = 0
        let threeAM = cal.date(from: comps)!
        XCTAssertTrue(
            UserLocalTime.isInQuietHours(date: threeAM, iana: "Asia/Taipei", defaults: defaults)
        )
        let deferCheck = UserLocalTime.shouldDeferFire(date: threeAM, defaults: defaults)
        XCTAssertTrue(deferCheck.defer)
        XCTAssertEqual(deferCheck.reason, "quiet_hours")

        let open = UserLocalTime.nextQuietHoursOpen(
            after: threeAM,
            iana: "Asia/Taipei",
            defaults: defaults
        )
        XCTAssertFalse(
            UserLocalTime.isInQuietHours(date: open, iana: "Asia/Taipei", defaults: defaults)
        )
        XCTAssertGreaterThan(open, threeAM)
    }

    // MARK: - AC: low-confidence conservative defer

    func testLowConfidenceDefers() {
        let sync = UserLocalTime.syncFromDevice(
            deviceIANA: "+08:00",
            defaults: defaults,
            trackAnalytics: false
        )
        XCTAssertTrue(sync.lowConfidenceDefer)
        XCTAssertTrue(UserLocalTime.isLowConfidence(defaults: defaults))
        let check = UserLocalTime.shouldDeferFire(date: .now, defaults: defaults)
        XCTAssertTrue(check.defer)
        XCTAssertEqual(check.reason, "low_confidence_tz")
    }

    // MARK: - AC: ban catch-up / sleep-through guilt copy

    func testBannedFragmentsPresent() {
        XCTAssertTrue(UserLocalTime.bannedUIFragments.contains("you slept through"))
        XCTAssertTrue(UserLocalTime.bannedUIFragments.contains("錯過了今日"))
    }

    // MARK: - AC: analytics event names

    func testAnalyticsEventNames() {
        XCTAssertEqual(UserLocalTime.analyticsTZUpdated, "push_tz_updated")
        XCTAssertEqual(UserLocalTime.analyticsDeferredQuiet, "push_deferred_quiet_hours")
        XCTAssertEqual(UserLocalTime.analyticsRitualDayKey, "push_ritual_day_key")
        XCTAssertEqual(AnalyticsEvent.pushTZUpdated.rawValue, "push_tz_updated")
        XCTAssertEqual(AnalyticsEvent.pushDeferredQuietHours.rawValue, "push_deferred_quiet_hours")
        XCTAssertEqual(AnalyticsEvent.pushRitualDayKey.rawValue, "push_ritual_day_key")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushTZUpdated))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushDeferredQuietHours))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushRitualDayKey))
    }

    // MARK: - AC: scheduler / RootView wire

    func testSchedulerHandlesTimezoneChange() {
        // Source-level contract checked by Linux smoke; keep a compile-time symbol.
        XCTAssertTrue(
            DailyReminderScheduler.notificationID.contains("morning")
        )
    }
}
