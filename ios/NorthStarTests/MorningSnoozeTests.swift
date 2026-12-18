import XCTest
@testable import NorthStar

/// NS-143 — morning 「稍後再看」 same-day calm-window snooze.
@MainActor
final class MorningSnoozeTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!
    private let suiteName = "northstar.tests.morningSnooze"

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        defaults.removePersistentDomain(forName: suiteName)
        memory = nil
        defaults = nil
    }

    // MARK: - Copy / ban list

    func testCopyIsTraditionalChineseWithoutFOMO() {
        XCTAssertEqual(MorningSnoozeCopy.actionZh, "稍後再看")
        XCTAssertEqual(MorningSnoozeCopy.remindLaterZh, "等一下再提醒我")
        XCTAssertFalse(MorningSnoozeStore.containsBannedLanguage(MorningSnoozeCopy.actionZh))
        XCTAssertFalse(MorningSnoozeStore.containsBannedLanguage(MorningSnoozeCopy.remindLaterZh))
        XCTAssertFalse(MorningSnoozeStore.containsBannedLanguage(MorningSnoozeCopy.settingsNoteZh))
        XCTAssertTrue(MorningSnoozeStore.containsBannedLanguage("錯過今天就來不及了"))
        XCTAssertTrue(MorningSnoozeStore.containsBannedLanguage("再不看就沒了"))
    }

    func testActionIdAndAnalyticsNames() {
        XCTAssertEqual(PushCadenceSettings.morningSnoozeActionId, "MORNING_SNOOZE")
        XCTAssertEqual(MorningSnoozeStore.tappedAnalyticsName, "push_snooze_tapped")
        XCTAssertEqual(MorningSnoozeStore.deliveredAnalyticsName, "push_snooze_delivered")
        XCTAssertEqual(AnalyticsEvent.pushSnoozeTapped.rawValue, "push_snooze_tapped")
        XCTAssertEqual(AnalyticsEvent.pushSnoozeDelivered.rawValue, "push_snooze_delivered")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushSnoozeTapped))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushSnoozeDelivered))
    }

    // MARK: - Once per ritual day

    func testSnoozeOncePerDayThenNoOps() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Taipei")!
        let morning = cal.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 8, minute: 5))!

        XCTAssertEqual(MorningSnoozeStore.state(on: morning, calendar: cal, defaults: defaults), .none)
        XCTAssertTrue(MorningSnoozeStore.isAvailable(on: morning, calendar: cal, defaults: defaults, ritualDone: false))

        let fire = MorningSnoozeStore.calmWindowFireDate(
            from: morning,
            iana: "Asia/Taipei",
            defaults: defaults,
            ritualHour: 8,
            ritualMinute: 0,
            ritualDone: false
        )
        XCTAssertNotNil(fire)
        XCTAssertTrue(
            MorningSnoozeStore.markSnoozed(on: morning, calendar: cal, defaults: defaults, fireDate: fire)
        )
        XCTAssertEqual(MorningSnoozeStore.state(on: morning, calendar: cal, defaults: defaults), .snoozed)
        XCTAssertFalse(MorningSnoozeStore.isAvailable(on: morning, calendar: cal, defaults: defaults, ritualDone: false))
        XCTAssertNil(
            MorningSnoozeStore.calmWindowFireDate(
                from: morning,
                iana: "Asia/Taipei",
                defaults: defaults,
                ritualDone: false
            )
        )
        XCTAssertFalse(
            MorningSnoozeStore.markSnoozed(on: morning, calendar: cal, defaults: defaults)
        )
    }

    func testRitualCompleteHidesSnooze() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Taipei")!
        let morning = cal.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 9))!

        XCTAssertNil(
            MorningSnoozeStore.calmWindowFireDate(
                from: morning,
                iana: "Asia/Taipei",
                defaults: defaults,
                ritualDone: true
            )
        )
        XCTAssertFalse(
            MorningSnoozeStore.isAvailable(on: morning, calendar: cal, defaults: defaults, ritualDone: true)
        )
    }

    // MARK: - Calm window math

    func testCalmWindowMaxOfOffsetQuietEndAndRitualClock() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Taipei")!

        // 06:30 inside quiet hours (22–07); ritual 08:00; offset +45 → 07:15.
        // max(07:15, quietEnd=07:00, ritual=08:00) = 08:00.
        let early = cal.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 6, minute: 30))!
        let fireEarly = MorningSnoozeStore.calmWindowFireDate(
            from: early,
            iana: "Asia/Taipei",
            defaults: defaults,
            offsetMinutes: 45,
            ritualHour: 8,
            ritualMinute: 0,
            quietStartHour: 22,
            quietEndHour: 7,
            ritualDone: false
        )
        XCTAssertNotNil(fireEarly)
        let earlyComps = cal.dateComponents([.hour, .minute], from: fireEarly!)
        XCTAssertEqual(earlyComps.hour, 8)
        XCTAssertEqual(earlyComps.minute, 0)

        // 08:10 past ritual; offset +45 → 08:55 wins.
        let late = cal.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 8, minute: 10))!
        let fireLate = MorningSnoozeStore.calmWindowFireDate(
            from: late,
            iana: "Asia/Taipei",
            defaults: defaults,
            offsetMinutes: 45,
            ritualHour: 8,
            ritualMinute: 0,
            quietStartHour: 22,
            quietEndHour: 7,
            ritualDone: false
        )
        XCTAssertNotNil(fireLate)
        let lateComps = cal.dateComponents([.hour, .minute], from: fireLate!)
        XCTAssertEqual(lateComps.hour, 8)
        XCTAssertEqual(lateComps.minute, 55)
    }

    func testCalmWindowNeverOvernightBreakthrough() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Taipei")!
        // 23:30 — offset lands next day; same-day slot unavailable.
        let night = cal.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 23, minute: 30))!
        let fire = MorningSnoozeStore.calmWindowFireDate(
            from: night,
            iana: "Asia/Taipei",
            defaults: defaults,
            offsetMinutes: 45,
            ritualHour: 8,
            ritualMinute: 0,
            quietStartHour: 22,
            quietEndHour: 7,
            ritualDone: false
        )
        XCTAssertNil(fire)
    }

    func testDeliveredStateAndPayloadMarker() {
        let key = "2026-12-18"
        XCTAssertFalse(MorningSnoozeStore.markDelivered(dayKey: key, defaults: defaults))
        XCTAssertTrue(MorningSnoozeStore.markSnoozed(on: Date(), defaults: defaults))
        // markSnoozed uses today's key — re-key for deterministic assert:
        let today = MorningSnoozeStore.dayKey(defaults: defaults)
        XCTAssertTrue(MorningSnoozeStore.markDelivered(dayKey: today, defaults: defaults))
        XCTAssertEqual(MorningSnoozeStore.state(dayKey: today, defaults: defaults), .delivered)

        let info: [AnyHashable: Any] = [MorningSnoozeStore.userInfoSnoozeKey: "1"]
        XCTAssertTrue(MorningSnoozeStore.isSnoozePayload(userInfo: info))
        XCTAssertFalse(MorningSnoozeStore.isSnoozePayload(userInfo: [:]))
    }

    // MARK: - Wiring smoke (source contracts)

    func testNotificationCategoryRegistersMorningSnooze() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let push = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Services/PushNotificationService.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(push.contains("morningSnoozeActionId"))
        XCTAssertTrue(push.contains("MorningSnoozeCopy.actionZh"))
        XCTAssertTrue(push.contains("snoozeMorningOnce"))

        let app = try String(
            contentsOf: root.appendingPathComponent("NorthStar/NorthStarApp.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(app.contains("isMorningSnooze"))
        XCTAssertTrue(app.contains("trackPushSnoozeDelivered"))

        let profile = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/ProfileView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(profile.contains("profile.pushSnoozeNote"))
        XCTAssertTrue(profile.contains("MorningSnoozeCopy.settingsNoteZh"))

        let daily = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("MorningSnoozeBanner"))
        XCTAssertTrue(daily.contains("showMorningSnoozeOffer"))
        XCTAssertTrue(daily.contains("handleMorningSnoozeFromDaily"))
    }

    func testSchedulerUsesPassiveInterruptionOnSnooze() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let scheduler = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Services/DailyReminderScheduler.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(scheduler.contains("snoozeMorningOnce"))
        XCTAssertTrue(scheduler.contains("isSnoozeFollowUp"))
        XCTAssertTrue(scheduler.contains("PushInterruptionPolicy.apply"))
        XCTAssertTrue(scheduler.contains("MorningSnoozeStore.userInfoSnoozeKey"))
    }

    func testAnalyticsHelpersEmitOutsideCoreFunnel() {
        AnalyticsService.shared.trackPushSnoozeTapped(dayKey: "2026-12-18", surface: "notification")
        AnalyticsService.shared.trackPushSnoozeDelivered(dayKey: "2026-12-18")
        XCTAssertEqual(memory.count(of: .pushSnoozeTapped), 1)
        XCTAssertEqual(memory.count(of: .pushSnoozeDelivered), 1)
        let delivered = memory.events.first { $0.name == AnalyticsEvent.pushSnoozeDelivered.rawValue }
        XCTAssertEqual(delivered?.properties["push_interruption_level"], "passive")
    }
}
