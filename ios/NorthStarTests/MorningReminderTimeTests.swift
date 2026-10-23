import XCTest
@testable import NorthStar

/// NS-87 — user-chosen morning ritual send time.
final class MorningReminderTimeTests: XCTestCase {
    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: "northstar.push.morningReminderMinutes")
        PushCadenceSettings.quietHoursStartHour = PushCadenceSettings.defaultQuietStartHour
        PushCadenceSettings.quietHoursEndHour = PushCadenceSettings.defaultQuietEndHour
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: "northstar.push.morningReminderMinutes")
        super.tearDown()
    }

    func testDefaultMorningClockIs0800() {
        XCTAssertEqual(PushCadenceSettings.defaultMorningHour, 8)
        XCTAssertEqual(PushCadenceSettings.defaultMorningMinute, 0)
        XCTAssertEqual(DailyReminderScheduler.defaultHour, 8)
        XCTAssertEqual(PushCadenceSettings.morningSendHour, 8)
        XCTAssertEqual(PushCadenceSettings.morningSendMinute, 0)
        XCTAssertEqual(PushCadenceSettings.morningWindowLabelZh, "08:00")
        XCTAssertEqual(PushCadenceSettings.morningSendTimeAPI, "08:00")
    }

    func testSetMorningSendTimePersistsOutsideQuietHours() {
        let clamped = PushCadenceSettings.setMorningSendTime(hour: 9, minute: 30)
        XCTAssertFalse(clamped)
        XCTAssertEqual(PushCadenceSettings.morningSendHour, 9)
        XCTAssertEqual(PushCadenceSettings.morningSendMinute, 30)
        XCTAssertEqual(PushCadenceSettings.morningHourBucket, "09")
    }

    func testQuietHoursClampIsNotSilent() {
        // 06:00 is inside default quiet 22→07 → clamp to 07:00
        let clamped = PushCadenceSettings.setMorningSendTime(hour: 6, minute: 0)
        XCTAssertTrue(clamped)
        XCTAssertEqual(PushCadenceSettings.morningSendHour, 7)
        XCTAssertEqual(PushCadenceSettings.morningSendMinute, 0)

        let eveningClamp = PushCadenceSettings.clampMorningMinutes(23 * 60)
        XCTAssertTrue(eveningClamp.clamped)
        XCTAssertEqual(eveningClamp.minutes / 60, 21)
    }

    func testInvitationCopyHasNoGuiltLanguage() {
        XCTAssertEqual(PushCadenceSettings.morningTimeLabelZh, "晨間提醒時間")
        XCTAssertTrue(PushCadenceSettings.morningTimeInviteZh.contains("早晨片刻"))
        for fragment in PushCadenceSettings.bannedMorningClockFragments {
            XCTAssertFalse(
                PushCadenceSettings.morningTimeInviteZh.localizedCaseInsensitiveContains(fragment),
                "invite copy must not contain \(fragment)"
            )
            XCTAssertFalse(
                PushCadenceSettings.morningTimeInviteEn.localizedCaseInsensitiveContains(fragment),
                "EN invite must not contain \(fragment)"
            )
        }
    }

    func testAnalyticsEventsOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.pushSendTimeSet.rawValue, "push_send_time_set")
        XCTAssertEqual(AnalyticsEvent.pushScheduledAt.rawValue, "push_scheduled_at")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushSendTimeSet))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushScheduledAt))
    }

    func testPreferencesRequestEncodesMorningSendTime() throws {
        let body = PushPreferencesRequest(
            dailyPushEnabled: true,
            eveningWindDownEnabled: false,
            quietHoursStart: "22:00",
            quietHoursEnd: "07:00",
            morningSendTime: "09:15",
            optOutReason: nil
        )
        let data = try JSONEncoder().encode(body)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["morning_send_time"] as? String, "09:15")
    }

    func testSchedulerUsesCadenceMorningClock() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let scheduler = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Services/DailyReminderScheduler.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(scheduler.contains("PushCadenceSettings.morningSendHour"))
        XCTAssertTrue(scheduler.contains("trackPushScheduledAt"))
        XCTAssertTrue(scheduler.contains("refreshIfNeeded"))
    }

    func testProfileHostsMorningTimePicker() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let profile = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/ProfileView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(profile.contains("PushCadenceSettings.morningTimeLabelZh"))
        XCTAssertTrue(profile.contains("profile.morningSendTime"))
        XCTAssertTrue(profile.contains("updateMorningSendTime"))
        XCTAssertTrue(profile.contains("PushCadenceSettings.morningTimeInviteZh"))
        XCTAssertTrue(profile.contains("shouldOfferSettingsRecovery"))
    }
}
