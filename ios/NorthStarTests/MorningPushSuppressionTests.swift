import XCTest
@testable import NorthStar

/// NS-100 — suppress morning nudge when Daily ritual already done.
final class MorningPushSuppressionTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suiteName = "northstar.tests.ns100.\(UUID().uuidString)"

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    // MARK: - AC: ritual-done = daily_open OR 「今日已讀」

    func testRitualDoneRequiresOpenOrComplete() {
        let cal = Calendar(identifier: .gregorian)
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 11
        comps.day = 5
        comps.hour = 7
        let morning = cal.date(from: comps)!

        XCTAssertFalse(
            MorningPushSuppression.isRitualDone(on: morning, defaults: defaults, calendar: cal)
        )

        WelcomeBackPolicy.recordDailyOpen(on: morning, defaults: defaults, calendar: cal)
        XCTAssertTrue(
            MorningPushSuppression.hasDailyOpen(on: morning, defaults: defaults, calendar: cal)
        )
        XCTAssertTrue(
            MorningPushSuppression.isRitualDone(on: morning, defaults: defaults, calendar: cal)
        )
    }

    func testRitualCompleteAloneCountsAsDone() {
        let cal = Calendar(identifier: .gregorian)
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 11
        comps.day = 5
        let day = cal.date(from: comps)!

        let marked = MorningRitualStore.markComplete(
            condition: MorningRitualCompleteCondition(
                identityVisible: true,
                primaryInsightSeen: true,
                usedCheckIn: false,
                usedExplicitDone: true
            ),
            on: day,
            calendar: cal,
            defaults: defaults
        )
        XCTAssertTrue(marked)
        XCTAssertTrue(
            MorningPushSuppression.hasRitualComplete(on: day, defaults: defaults, calendar: cal)
        )
        XCTAssertTrue(
            MorningPushSuppression.isRitualDone(on: day, defaults: defaults, calendar: cal)
        )
    }

    // MARK: - AC: morning nudge detection + foreground suppress

    func testIsMorningDailyNudgeFromSlot() {
        XCTAssertTrue(
            MorningPushSuppression.isMorningDailyNudge(
                userInfo: ["slot": "morning", "northstar_day": "2026-11-05"],
                categoryIdentifier: PushCadenceSettings.categoryId
            )
        )
        XCTAssertFalse(
            MorningPushSuppression.isMorningDailyNudge(
                userInfo: ["slot": "evening", "surface": "evening_wind_down"],
                categoryIdentifier: PushCadenceSettings.categoryId
            )
        )
        XCTAssertTrue(
            MorningPushSuppression.isMorningDailyNudge(
                userInfo: ["type": "daily_morning", "reading_date": "2026-11-05"],
                categoryIdentifier: nil
            )
        )
    }

    func testShouldSuppressForegroundBannerOnlyMorning() {
        XCTAssertTrue(
            MorningPushSuppression.shouldSuppressForegroundBanner(
                userInfo: ["slot": "morning"],
                categoryIdentifier: PushCadenceSettings.categoryId
            )
        )
        XCTAssertFalse(
            MorningPushSuppression.shouldSuppressForegroundBanner(
                userInfo: ["slot": "evening", "surface": "evening_wind_down"],
                categoryIdentifier: PushCadenceSettings.categoryId
            )
        )
    }

    // MARK: - AC: analytics outside coreFunnel

    func testAnalyticsEventsOutsideCoreFunnel() {
        XCTAssertEqual(
            MorningPushSuppression.suppressedAlreadyDoneEvent,
            "push_morning_suppressed_already_done"
        )
        XCTAssertEqual(
            MorningPushSuppression.suppressedForegroundEvent,
            "push_morning_suppressed_foreground"
        )
        XCTAssertEqual(MorningPushSuppression.sentEvent, "push_morning_sent")
        XCTAssertEqual(
            AnalyticsEvent.pushMorningSuppressedAlreadyDone.rawValue,
            "push_morning_suppressed_already_done"
        )
        XCTAssertEqual(
            AnalyticsEvent.pushMorningSuppressedForeground.rawValue,
            "push_morning_suppressed_foreground"
        )
        XCTAssertEqual(AnalyticsEvent.pushMorningSent.rawValue, "push_morning_sent")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushMorningSuppressedAlreadyDone))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushMorningSuppressedForeground))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushMorningSent))
    }

    // MARK: - AC: silent — no streak / FOMO language in event names

    func testNoStreakOrShameInEventNames() {
        let names = [
            AnalyticsEvent.pushMorningSuppressedAlreadyDone.rawValue,
            AnalyticsEvent.pushMorningSuppressedForeground.rawValue,
            AnalyticsEvent.pushMorningSent.rawValue,
        ]
        for name in names {
            XCTAssertFalse(name.contains("streak"))
            XCTAssertFalse(name.contains("shame"))
            XCTAssertFalse(name.contains("fomo"))
            XCTAssertFalse(name.contains("missed"))
        }
    }
}
