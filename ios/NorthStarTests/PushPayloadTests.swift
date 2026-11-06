import XCTest
@testable import NorthStar

/// NS-101 — Push 「今日一句」 payload contract.
final class PushPayloadTests: XCTestCase {
    func testBodyMatchesGuidanceHeadline() {
        let profile = sampleWoodProfile()
        let day = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 6))!
        let defaults = UserDefaults(suiteName: "northstar.tests.payload.\(UUID().uuidString)")!
        let guidance = DailyGuidanceLibrary.guidance(for: day, profile: profile)
        let payload = DailyGuidanceLibrary.morningPushPayload(
            for: day,
            profile: profile,
            record: true,
            defaults: defaults
        )
        XCTAssertEqual(
            payload.body,
            PushPayloadBuilder.sanitizeAndTruncate(guidance.headline)
        )
        XCTAssertEqual(payload.payloadSource, PushPayloadBuilder.payloadSource)
        XCTAssertEqual(payload.userInfo["payload_source"], "jin_yi_ju")
        XCTAssertEqual(payload.userInfo["from"], "push")
        XCTAssertFalse(payload.body.contains("紫微入"))
    }

    func testTitleIsSoftIdentityNotSecondClaim() {
        let title = PushPayloadBuilder.softTitle(dayMaster: "乙木")
        XCTAssertTrue(title.contains(Brand.appName))
        XCTAssertTrue(title.contains("乙木"))
        XCTAssertFalse(title.localizedCaseInsensitiveContains("unlock"))
        XCTAssertFalse(title.contains("升級"))

        let brandOnly = PushPayloadBuilder.softTitle(dayMaster: nil)
        XCTAssertTrue(brandOnly.contains("今天這一句"))
    }

    func testBannedPhrasesRejected() {
        let banned = [
            "升級解鎖完整運勢",
            "unlock your chart",
            "open to see what's coming",
            "打開才看得到",
            "連續打卡斷簽",
            "今天大凶",
            "paywall trial",
        ]
        for line in banned {
            XCTAssertTrue(PushPayloadBuilder.containsBanned(line), line)
            let sanitized = PushPayloadBuilder.sanitizeAndTruncate(line)
            XCTAssertFalse(PushPayloadBuilder.containsBanned(sanitized), sanitized)
            XCTAssertEqual(sanitized, PushPayloadBuilder.safeFallbackZh)
        }
    }

    func testFaithfulTruncationUnderFiftyChars() {
        let long = String(repeating: "甲", count: 80)
        let cut = PushPayloadBuilder.truncateFaithfully(long, maxChars: 50)
        XCTAssertLessThanOrEqual(cut.count, 51)
        XCTAssertTrue(cut.hasSuffix("…"))
    }

    func testDeepLinkOpensDailyWithPayloadSource() {
        let url = PushPayloadBuilder.deepLinkURL(dayKey: "2026-11-06")
        XCTAssertEqual(AppTab.from(url: url), .daily)
        XCTAssertTrue(PushPayloadBuilder.isPushSource(url))
        XCTAssertEqual(PushPayloadBuilder.payloadSource(from: url), "jin_yi_ju")
        XCTAssertFalse(url.absoluteString.localizedCaseInsensitiveContains("paywall"))
    }

    func testPendingOpenConsumedOnceByDailyOpen() {
        let defaults = UserDefaults(suiteName: "northstar.tests.pending.\(UUID().uuidString)")!
        PushPayloadBuilder.PendingOpen.store(
            payloadSource: "jin_yi_ju",
            day: "2026-11-06",
            defaults: defaults
        )
        let first = PushPayloadBuilder.PendingOpen.consumePayloadSource(defaults: defaults)
        let second = PushPayloadBuilder.PendingOpen.consumePayloadSource(defaults: defaults)
        XCTAssertEqual(first, "jin_yi_ju")
        XCTAssertNil(second)
    }

    func testAnalyticsEventOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.pushTapped.rawValue, "push_tapped")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushTapped))
        XCTAssertTrue(AnalyticsEvent.coreFunnel.contains(.dailyOpen))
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
