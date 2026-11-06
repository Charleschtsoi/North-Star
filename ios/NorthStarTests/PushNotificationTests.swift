import XCTest
@testable import NorthStar

/// NS-34 — APNs morning push acceptance coverage (copy + registration encoding).
final class PushNotificationTests: XCTestCase {
    func testPushCopyUsesJinYiJuContract() {
        // NS-101 supersedes dual bait composite: body == guidance.headline (今日一句).
        let profile = sampleWoodProfile()
        let day = Calendar.current.date(from: DateComponents(year: 2026, month: 9, day: 5))!
        let defaults = UserDefaults(suiteName: "northstar.tests.push.\(UUID().uuidString)")!
        let guidance = DailyGuidanceLibrary.guidance(for: day, profile: profile)
        let body = DailyGuidanceLibrary.notificationBody(
            for: day,
            profile: profile,
            record: false,
            defaults: defaults
        )
        let expected = PushPayloadBuilder.sanitizeAndTruncate(guidance.headline)
        XCTAssertEqual(body, expected, body)
        XCTAssertFalse(body.contains("紫微入"), body)
        for fear in ["大凶", "血光", "家破人亡", "unlock", "升級"] {
            XCTAssertFalse(body.localizedCaseInsensitiveContains(fear), body)
        }
    }

    func testMorningHourDefaultIsEight() {
        XCTAssertEqual(DailyReminderScheduler.defaultHour, 8)
    }

    func testDeviceRegistrationEncodesApnsTokenKey() throws {
        let body = DeviceRegistrationRequest(
            apnsToken: String(repeating: "ab", count: 32),
            timezone: "Asia/Taipei",
            environment: "sandbox",
            dailyPushEnabled: true
        )
        let data = try JSONEncoder().encode(body)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertNotNil(json["apns_token"])
        XCTAssertEqual(json["daily_push_enabled"] as? Bool, true)
        XCTAssertEqual(json["timezone"] as? String, "Asia/Taipei")
    }

    private func sampleWoodProfile() -> LocalUserProfile {
        LocalUserProfile(
            displayName: "測試",
            gender: "female",
            birthYear: 1990,
            birthMonth: 5,
            birthDay: 15,
            birthHour: 10,
            birthMinute: 30,
            latitude: 25.033,
            longitude: 121.565,
            timezoneName: "Asia/Taipei"
        )
    }
}
