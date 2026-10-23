import XCTest
@testable import NorthStar

/// NS-61 — ethical cadence, quiet hours, mute actions.
final class PushCadenceTests: XCTestCase {
    func testDefaultQuietHoursAndCaps() {
        XCTAssertEqual(PushCadenceSettings.defaultQuietStartHour, 22)
        XCTAssertEqual(PushCadenceSettings.defaultQuietEndHour, 7)
        XCTAssertEqual(PushCadenceSettings.dailyCap(eveningEnabled: false), 1)
        XCTAssertEqual(PushCadenceSettings.dailyCap(eveningEnabled: true), 2)
        XCTAssertEqual(DailyReminderScheduler.defaultHour, 8)
    }

    func testQuietHoursOvernightWindow() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Taipei")!
        let late = cal.date(from: DateComponents(year: 2026, month: 10, day: 8, hour: 23))!
        let morning = cal.date(from: DateComponents(year: 2026, month: 10, day: 8, hour: 8))!
        XCTAssertTrue(
            PushCadenceSettings.inQuietHours(date: late, calendar: cal, startHour: 22, endHour: 7)
        )
        XCTAssertFalse(
            PushCadenceSettings.inQuietHours(date: morning, calendar: cal, startHour: 22, endHour: 7)
        )
    }

    func testMuteActionIdentifiers() {
        XCTAssertEqual(PushCadenceSettings.mute24hActionId, "MUTE_24H")
        XCTAssertEqual(PushCadenceSettings.mute7dActionId, "MUTE_7D")
        XCTAssertEqual(PushCadenceSettings.categoryId, "northstar.daily.ethical")
    }

    func testAnalyticsEventNames() {
        XCTAssertEqual(AnalyticsEvent.pushMute24h.rawValue, "push_mute_24h")
        XCTAssertEqual(AnalyticsEvent.pushOptOut.rawValue, "push_opt_out")
        // Core funnel list stays NS-50-stable (companions stay outside).
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushMute24h))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushOptOut))
    }

    func testMutePreferencesRequestEncoding() throws {
        let body = PushPreferencesRequest(
            dailyPushEnabled: false,
            eveningWindDownEnabled: true,
            quietHoursStart: "22:00",
            quietHoursEnd: "07:00",
            morningSendTime: "08:00",
            optOutReason: "too_many"
        )
        let data = try JSONEncoder().encode(body)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["daily_push_enabled"] as? Bool, false)
        XCTAssertEqual(json["evening_wind_down_enabled"] as? Bool, true)
        XCTAssertEqual(json["quiet_hours_start"] as? String, "22:00")
        XCTAssertEqual(json["opt_out_reason"] as? String, "too_many")
    }
}
