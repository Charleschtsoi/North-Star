import XCTest
import UserNotifications
@testable import NorthStar

/// NS-153 — 「先安靜一陣子」 after ignored re-activation touches.
final class ReactivationQuietTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suiteName = "northstar.tests.ns153.\(UUID().uuidString)"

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

    // MARK: - AC: reactivation_touch types distinct from morning

    func testTouchTypesDistinctFromMorning() {
        XCTAssertEqual(
            ReactivationQuietSettings.TouchType.jieqiReinvite.rawValue,
            "jieqi_reinvite"
        )
        XCTAssertEqual(
            ReactivationQuietSettings.TouchType.kindValueRestatement.rawValue,
            "kind_value_restatement"
        )
        XCTAssertTrue(
            ReactivationQuietSettings.isReactivationTouch(
                userInfo: ["slot": "jieqi_reinvite"]
            )
        )
        XCTAssertFalse(
            ReactivationQuietSettings.isReactivationTouch(
                userInfo: ["slot": "morning"]
            )
        )
        XCTAssertFalse(
            MorningPushSuppression.isMorningDailyNudge(
                userInfo: ["slot": "jieqi_reinvite"],
                categoryIdentifier: PushCadenceSettings.categoryId
            )
        )
    }

    func testDismissDetection() {
        XCTAssertTrue(
            ReactivationQuietSettings.isReactivationDismiss(
                actionIdentifier: UNNotificationDismissActionIdentifier,
                userInfo: ["slot": "jieqi_reinvite", "term_id": "t1"],
                categoryIdentifier: PushCadenceSettings.categoryId
            )
        )
        XCTAssertFalse(
            ReactivationQuietSettings.isReactivationDismiss(
                actionIdentifier: UNNotificationDefaultActionIdentifier,
                userInfo: ["slot": "jieqi_reinvite"],
                categoryIdentifier: PushCadenceSettings.categoryId
            )
        )
    }

    // MARK: - AC: 48h no-open ignore window

    func testDeliveredWithoutOpenWithin48hCountsAsIgnore() {
        let sent = Date(timeIntervalSince1970: 1_700_000_000)
        let now = sent.addingTimeInterval(48 * 3600)
        XCTAssertTrue(
            ReactivationQuietSettings.shouldCountDeliveredAsIgnored(
                sentAt: sent,
                engagedAt: nil,
                now: now
            )
        )
        XCTAssertFalse(
            ReactivationQuietSettings.shouldCountDeliveredAsIgnored(
                sentAt: sent,
                engagedAt: sent.addingTimeInterval(3600),
                now: now
            )
        )
        XCTAssertFalse(
            ReactivationQuietSettings.shouldCountDeliveredAsIgnored(
                sentAt: sent,
                engagedAt: nil,
                now: sent.addingTimeInterval(47 * 3600)
            )
        )
    }

    // MARK: - AC: M=2 → reactivation_quiet_active

    func testTwoIgnoresEnterQuiet() {
        let r1 = ReactivationQuietSettings.recordIgnore(touchId: "term-a", defaults: defaults)
        XCTAssertEqual(r1.streak, 1)
        XCTAssertFalse(r1.enteredQuiet)

        let r2 = ReactivationQuietSettings.recordIgnore(touchId: "term-b", defaults: defaults)
        XCTAssertEqual(r2.streak, 2)
        XCTAssertTrue(r2.enteredQuiet)
        XCTAssertTrue(defaults.bool(forKey: "northstar.reactivation.quietActive"))
        XCTAssertTrue(defaults.bool(forKey: "northstar.reactivation.pendingNotice"))
    }

    func testSameTouchIgnoreCountedOnce() {
        _ = ReactivationQuietSettings.recordIgnore(touchId: "term-a", defaults: defaults)
        let again = ReactivationQuietSettings.recordIgnore(touchId: "term-a", defaults: defaults)
        XCTAssertEqual(again.streak, 1)
        XCTAssertTrue(again.alreadyCounted)
        XCTAssertFalse(again.enteredQuiet)
    }

    func testDefaultThresholdIsTwo() {
        XCTAssertEqual(ReactivationQuietSettings.defaultIgnoreThreshold, 2)
    }

    // MARK: - AC: calm notice + no guilt / urgency

    func testQuietNoticeIsCalmAndGuiltFree() {
        XCTAssertFalse(
            ReactivationQuietSettings.copyContainsBannedGuilt(
                ReactivationQuietSettings.quietNoticeZh
            )
        )
        XCTAssertFalse(
            ReactivationQuietSettings.copyContainsBannedGuilt(
                ReactivationQuietSettings.profileStatusZh
            )
        )
        XCTAssertTrue(ReactivationQuietSettings.quietNoticeZh.contains("安靜一陣子"))
        XCTAssertNil(ReactivationQuietSettings.consumeQuietNotice(defaults: defaults))

        defaults.set(true, forKey: "northstar.reactivation.pendingNotice")
        let shown = ReactivationQuietSettings.consumeQuietNotice(defaults: defaults)
        XCTAssertEqual(shown, ReactivationQuietSettings.quietNoticeZh)
        XCTAssertNil(ReactivationQuietSettings.consumeQuietNotice(defaults: defaults))
    }

    // MARK: - AC: exit on meaningful open; reset; no backlog

    func testMeaningfulOpenExitsQuietAndResets() {
        _ = ReactivationQuietSettings.recordIgnore(touchId: "a", defaults: defaults)
        _ = ReactivationQuietSettings.recordIgnore(touchId: "b", defaults: defaults)
        XCTAssertTrue(defaults.bool(forKey: "northstar.reactivation.quietActive"))

        let exited = ReactivationQuietSettings.recordMeaningfulOpen(
            reason: .dailyOpen,
            defaults: defaults
        )
        XCTAssertTrue(exited)
        XCTAssertFalse(defaults.bool(forKey: "northstar.reactivation.quietActive"))
        XCTAssertEqual(defaults.integer(forKey: "northstar.reactivation.ignoreStreak"), 0)
        XCTAssertNil(defaults.object(forKey: "northstar.reactivation.lastSentAt"))
    }

    func testShouldSkipReactivationOutbound() {
        XCTAssertFalse(ReactivationQuietSettings.shouldSkipReactivationOutbound(isQuiet: false))
        XCTAssertTrue(ReactivationQuietSettings.shouldSkipReactivationOutbound(isQuiet: true))
    }

    // MARK: - AC: analytics event names

    func testAnalyticsEventNames() {
        XCTAssertEqual(ReactivationQuietSettings.ignoreCountEvent, "reactivation_ignore_count")
        XCTAssertEqual(ReactivationQuietSettings.quietEnteredEvent, "reactivation_quiet_entered")
        XCTAssertEqual(ReactivationQuietSettings.quietExitedEvent, "reactivation_quiet_exited")
        XCTAssertEqual(AnalyticsEvent.reactivationIgnoreCount.rawValue, "reactivation_ignore_count")
        XCTAssertEqual(AnalyticsEvent.reactivationQuietEntered.rawValue, "reactivation_quiet_entered")
        XCTAssertEqual(AnalyticsEvent.reactivationQuietExited.rawValue, "reactivation_quiet_exited")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.reactivationQuietEntered))
    }

    func testProfileCopy() {
        XCTAssertEqual(ReactivationQuietSettings.profileStatusZh, "再啟通知：等你回來再說")
        XCTAssertEqual(ReactivationQuietSettings.resumeCTAZh, "恢復季節提醒")
    }

    func testEvaluateDeliveryIgnoreAfterWindow() {
        let sent = Date(timeIntervalSince1970: 1_700_000_000)
        defaults.set("term-z", forKey: "northstar.reactivation.lastTouchId")
        defaults.set(sent.timeIntervalSince1970, forKey: "northstar.reactivation.lastSentAt")
        let now = sent.addingTimeInterval(49 * 3600)
        let result = ReactivationQuietSettings.evaluateDeliveryIgnore(
            now: now,
            defaults: defaults
        )
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.streak, 1)
        XCTAssertNil(defaults.object(forKey: "northstar.reactivation.lastSentAt"))
    }

    func testJieQiEvaluateGatesOnQuiet() {
        let lastOpen = Calendar.current.date(from: DateComponents(year: 2026, month: 2, day: 10, hour: 12))!
        let now = Calendar.current.date(from: DateComponents(year: 2026, month: 2, day: 25, hour: 12))!
        let blocked = JieQiReinvitePolicy.evaluate(
            lastOpenDayKey: "2026-02-10",
            todayKey: "2026-02-25",
            lastOpenAt: lastOpen,
            now: now,
            isPaused: false,
            reactivationQuietActive: true
        )
        XCTAssertFalse(blocked.eligible)
        XCTAssertEqual(blocked.reason, "reactivation_quiet")
    }
}
