import XCTest
import UserNotifications
@testable import NorthStar

/// NS-142 — Push interruption level Passive default · never Time Sensitive / Critical.
@MainActor
final class PushInterruptionPolicyTests: XCTestCase {
    private var memory: MemoryAnalyticsClient!

    override func setUp() {
        super.setUp()
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
        super.tearDown()
    }

    func testGuidanceDefaultsToPassive() {
        XCTAssertEqual(
            PushInterruptionPolicy.level(category: PushCadenceSettings.categoryId, slot: "morning"),
            .passive
        )
        XCTAssertEqual(
            PushInterruptionPolicy.level(
                category: PushCadenceSettings.eveningCategoryId,
                slot: "evening"
            ),
            .passive
        )
        XCTAssertEqual(PushInterruptionPolicy.defaultGuidance, .passive)
    }

    func testBannedLevelsCoercedForGuidance() {
        XCTAssertTrue(PushInterruptionPolicy.bannedForGuidance.contains(.timeSensitive))
        XCTAssertTrue(PushInterruptionPolicy.bannedForGuidance.contains(.critical))
        XCTAssertEqual(
            PushInterruptionPolicy.assertGuidanceSafe(.timeSensitive),
            .passive
        )
        XCTAssertEqual(
            PushInterruptionPolicy.assertGuidanceSafe(.critical),
            .passive
        )
        XCTAssertEqual(
            PushInterruptionPolicy.assertGuidanceSafe(.passive),
            .passive
        )
    }

    func testLocalContentInterruptionMatchesPolicy() {
        let content = UNMutableNotificationContent()
        content.title = "北辰"
        content.body = "今天先把力氣留給自己。"
        content.userInfo = ["slot": "morning"]
        let level = PushInterruptionPolicy.apply(
            to: content,
            category: PushCadenceSettings.categoryId,
            slot: "morning"
        )
        XCTAssertEqual(level, .passive)
        XCTAssertEqual(content.interruptionLevel, .passive)
        XCTAssertEqual(content.userInfo["interruption_level"] as? String, "passive")
    }

    func testSettingsCopyTraditionalChinese() {
        XCTAssertEqual(PushInterruptionPolicy.settingsNoteZh, "北辰不會用緊急通知打斷你")
        XCTAssertFalse(PushInterruptionPolicy.settingsNoteZh.isEmpty)
    }

    func testAnalyticsDimensionOnMorningSent() {
        AnalyticsService.shared.trackPushMorningSent(
            dayKey: "2026-12-17",
            channel: "local",
            interruptionLevel: "passive"
        )
        XCTAssertEqual(memory.count(of: .pushMorningSent), 1)
        let props = memory.events.last { $0.name == AnalyticsEvent.pushMorningSent.rawValue }?.properties
        XCTAssertEqual(props?["push_interruption_level"], "passive")
    }

    func testAnalyticsAlertsOnTimeSensitiveGuidance() {
        AnalyticsService.shared.trackPushMorningSent(
            dayKey: "2026-12-17",
            channel: "local",
            interruptionLevel: "time-sensitive"
        )
        XCTAssertEqual(memory.count(of: .pushInterruptionLevelAlert), 1)
        let sent = memory.events.last { $0.name == AnalyticsEvent.pushMorningSent.rawValue }?.properties
        // Coerced dimension still passive on the send event.
        XCTAssertEqual(sent?["push_interruption_level"], "passive")
    }
}
