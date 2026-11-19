import XCTest
import UserNotifications
@testable import NorthStar

/// NS-114 — auto-cooldown after consecutive ignored morning nudges.
final class PushCooldownTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suiteName = "northstar.tests.ns114.\(UUID().uuidString)"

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

    // MARK: - AC: ignore signal documentation + dismiss detection

    func testIgnoreSignalDocumented() {
        XCTAssertEqual(
            PushCooldownSettings.ignoreStreakEvent,
            "push_ignore_streak"
        )
        XCTAssertTrue(
            PushCooldownSettings.isMorningDismiss(
                actionIdentifier: UNNotificationDismissActionIdentifier,
                userInfo: ["slot": "morning"],
                categoryIdentifier: PushCadenceSettings.categoryId
            )
        )
        XCTAssertFalse(
            PushCooldownSettings.isMorningDismiss(
                actionIdentifier: UNNotificationDefaultActionIdentifier,
                userInfo: ["slot": "morning"],
                categoryIdentifier: PushCadenceSettings.categoryId
            )
        )
    }

    func testDeliveredWithoutOpenCountsAsIgnore() {
        XCTAssertTrue(
            PushCooldownSettings.shouldCountDeliveredAsIgnored(
                deliveredDay: "2026-11-17",
                engagedDay: nil,
                nextWindowDay: "2026-11-18"
            )
        )
        XCTAssertFalse(
            PushCooldownSettings.shouldCountDeliveredAsIgnored(
                deliveredDay: "2026-11-17",
                engagedDay: "2026-11-17",
                nextWindowDay: "2026-11-18"
            )
        )
        XCTAssertFalse(
            PushCooldownSettings.shouldCountDeliveredAsIgnored(
                deliveredDay: "2026-11-18",
                engagedDay: nil,
                nextWindowDay: "2026-11-18"
            )
        )
    }

    // MARK: - AC: N=3 consecutive ignores → cooldown

    func testThreeIgnoresEnterCooldown() {
        let r1 = PushCooldownSettings.recordIgnore(dayKey: "2026-11-15", defaults: defaults)
        XCTAssertEqual(r1.streak, 1)
        XCTAssertFalse(r1.enteredCooldown)

        let r2 = PushCooldownSettings.recordIgnore(dayKey: "2026-11-16", defaults: defaults)
        XCTAssertEqual(r2.streak, 2)
        XCTAssertFalse(r2.enteredCooldown)

        let r3 = PushCooldownSettings.recordIgnore(dayKey: "2026-11-17", defaults: defaults)
        XCTAssertEqual(r3.streak, 3)
        XCTAssertTrue(r3.enteredCooldown)
        XCTAssertTrue(defaults.bool(forKey: "northstar.push.cooldownActive"))
        XCTAssertTrue(defaults.bool(forKey: "northstar.push.cooldownPendingNotice"))
    }

    func testSameDayIgnoreCountedOnce() {
        _ = PushCooldownSettings.recordIgnore(dayKey: "2026-11-15", defaults: defaults)
        let again = PushCooldownSettings.recordIgnore(dayKey: "2026-11-15", defaults: defaults)
        XCTAssertEqual(again.streak, 1)
        XCTAssertTrue(again.alreadyCounted)
        XCTAssertFalse(again.enteredCooldown)
    }

    func testConfigurableThreshold() {
        defaults.set(2, forKey: "northstar.push.ignoreThreshold")
        _ = PushCooldownSettings.recordIgnore(dayKey: "2026-11-15", defaults: defaults)
        let r2 = PushCooldownSettings.recordIgnore(dayKey: "2026-11-16", defaults: defaults)
        XCTAssertTrue(r2.enteredCooldown)
        XCTAssertEqual(r2.streak, 2)
    }

    // MARK: - AC: calm notice + no guilt copy

    func testCooldownNoticeIsCalmAndGuiltFree() {
        XCTAssertFalse(
            PushCooldownSettings.copyContainsBannedGuilt(PushCooldownSettings.cooldownNoticeZh)
        )
        XCTAssertFalse(
            PushCooldownSettings.copyContainsBannedGuilt(PushCooldownSettings.profileStatusZh)
        )
        XCTAssertTrue(PushCooldownSettings.cooldownNoticeZh.contains("歇一下"))
        let notice = PushCooldownSettings.consumeCooldownNotice(defaults: defaults)
        // No pending yet.
        XCTAssertNil(notice)

        defaults.set(true, forKey: "northstar.push.cooldownPendingNotice")
        let shown = PushCooldownSettings.consumeCooldownNotice(defaults: defaults)
        XCTAssertEqual(shown, PushCooldownSettings.cooldownNoticeZh)
        XCTAssertNil(PushCooldownSettings.consumeCooldownNotice(defaults: defaults))
    }

    // MARK: - AC: exit on meaningful open; no backlog

    func testMeaningfulOpenExitsCooldownAndResetsStreak() {
        defaults.set(3, forKey: "northstar.push.morningIgnoreStreak")
        defaults.set(true, forKey: "northstar.push.cooldownActive")
        let exited = PushCooldownSettings.recordMeaningfulOpen(
            dayKey: "2026-11-18",
            reason: .dailyOpen,
            defaults: defaults
        )
        XCTAssertTrue(exited)
        XCTAssertEqual(defaults.integer(forKey: "northstar.push.morningIgnoreStreak"), 0)
        XCTAssertFalse(defaults.bool(forKey: "northstar.push.cooldownActive"))
        XCTAssertEqual(
            defaults.string(forKey: "northstar.push.lastMorningEngagedDay"),
            "2026-11-18"
        )
    }

    func testShouldSkipMorningOnlyWhenCooldownActive() {
        XCTAssertFalse(PushCooldownSettings.shouldSkipMorningSend(isInCooldown: false))
        XCTAssertTrue(PushCooldownSettings.shouldSkipMorningSend(isInCooldown: true))
    }

    // MARK: - AC: analytics names + Profile copy

    func testAnalyticsEventNames() {
        XCTAssertEqual(PushCooldownSettings.ignoreStreakEvent, "push_ignore_streak")
        XCTAssertEqual(PushCooldownSettings.cooldownEnteredEvent, "push_cooldown_entered")
        XCTAssertEqual(PushCooldownSettings.cooldownExitedEvent, "push_cooldown_exited")
        XCTAssertEqual(PushCooldownSettings.optOutEvent, "push_opt_out")
        XCTAssertEqual(AnalyticsEvent.pushIgnoreStreak.rawValue, "push_ignore_streak")
        XCTAssertEqual(AnalyticsEvent.pushCooldownEntered.rawValue, "push_cooldown_entered")
        XCTAssertEqual(AnalyticsEvent.pushCooldownExited.rawValue, "push_cooldown_exited")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushIgnoreStreak))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushCooldownEntered))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushCooldownExited))
        XCTAssertEqual(PushCooldownSettings.profileStatusZh, "晨間提醒：暫時休息中")
        XCTAssertEqual(PushCooldownSettings.resumeCTAZh, "恢復提醒")
    }

    func testEvaluateDeliveryIgnoreBeforeNextWindow() {
        defaults.set("2026-11-17", forKey: "northstar.push.lastMorningDeliveredDay")
        let cal = Calendar(identifier: .gregorian)
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 11
        comps.day = 18
        comps.hour = 8
        let now = cal.date(from: comps)!
        let result = PushCooldownSettings.evaluateDeliveryIgnoreBeforeNextWindow(
            now: now,
            calendar: cal,
            defaults: defaults
        )
        XCTAssertEqual(result?.streak, 1)
        XCTAssertFalse(result?.enteredCooldown ?? true)
    }
}
