import XCTest
@testable import NorthStar

/// NS-70 — Retention intentional Pause ritual (agency mute).
@MainActor
final class GuidancePauseTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        GuidancePauseSettings.pauseUntil = nil
        GuidancePauseSettings.pendingWelcomeAfterPause = false
        GuidancePauseSettings.lastIdentityLine = nil
        PushCadenceSettings.muteUntil = nil
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        GuidancePauseSettings.pauseUntil = nil
        GuidancePauseSettings.pendingWelcomeAfterPause = false
        GuidancePauseSettings.lastIdentityLine = nil
        memory = nil
    }

    // MARK: - AC: finite durations 3 / 7 / 14 / custom

    func testPresetDurations() {
        XCTAssertEqual(GuidancePauseSettings.presetDays, [3, 7, 14])
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Taipei")!
        let start = cal.date(from: DateComponents(year: 2026, month: 10, day: 17, hour: 10))!
        let until = GuidancePauseSettings.startPause(days: 7, from: start, calendar: cal)
        XCTAssertTrue(GuidancePauseSettings.isPaused)
        let status = GuidancePauseSettings.statusLabelZh(calendar: cal)
        XCTAssertNotNil(status)
        XCTAssertTrue(status!.hasPrefix("暫停至"))
        // End is start-of-day + 7 days (exclusive).
        let expected = cal.date(byAdding: .day, value: 7, to: cal.startOfDay(for: start))!
        XCTAssertEqual(until, expected)

        let custom = cal.date(from: DateComponents(year: 2026, month: 11, day: 1))!
        let customUntil = GuidancePauseSettings.startPause(until: custom, calendar: cal)
        XCTAssertEqual(customUntil, cal.startOfDay(for: custom))
    }

    func testStatusLabelAndEarlyResume() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Taipei")!
        let start = cal.date(from: DateComponents(year: 2026, month: 10, day: 17, hour: 9))!
        _ = GuidancePauseSettings.startPause(days: 3, from: start, calendar: cal)
        XCTAssertTrue(GuidancePauseSettings.isPaused)
        XCTAssertFalse(GuidancePauseSettings.pendingWelcomeAfterPause)

        GuidancePauseSettings.resumeEarly()
        XCTAssertFalse(GuidancePauseSettings.isPaused)
        XCTAssertTrue(GuidancePauseSettings.pendingWelcomeAfterPause)
        XCTAssertTrue(GuidancePauseSettings.consumePendingWelcome())
        XCTAssertFalse(GuidancePauseSettings.pendingWelcomeAfterPause)
    }

    func testAutoExpiryQueuesWelcome() {
        GuidancePauseSettings.pauseUntil = Date().addingTimeInterval(-60)
        XCTAssertTrue(GuidancePauseSettings.consumeAutoExpiryIfNeeded())
        XCTAssertNil(GuidancePauseSettings.pauseUntil)
        XCTAssertTrue(GuidancePauseSettings.pendingWelcomeAfterPause)
    }

    // MARK: - AC: suppress notifications while paused

    func testSuppressesNotificationsWhilePaused() {
        _ = GuidancePauseSettings.startPause(days: 3)
        XCTAssertTrue(GuidancePauseSettings.isPaused)
        PushCadenceSettings.eveningWindDownEnabled = true
        PushCadenceSettings.eveningHour = 20
        var cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: .now)
        comps.hour = 20
        comps.minute = 0
        let evening = cal.date(from: comps) ?? .now
        XCTAssertFalse(
            EveningWindDownLibrary.mayScheduleLocalNotification(
                date: evening,
                calendar: cal,
                eveningEnabled: true,
                eveningHour: 20,
                isMuted: false,
                isPaused: true
            )
        )
        GuidancePauseSettings.resumeEarly()
        XCTAssertTrue(
            EveningWindDownLibrary.mayScheduleLocalNotification(
                date: evening,
                calendar: cal,
                eveningEnabled: true,
                eveningHour: 20,
                isMuted: false,
                isPaused: false
            ) || cal.component(.hour, from: evening) != 20
            || PushCadenceSettings.inQuietHours(date: evening, calendar: cal)
        )
    }

    func testBannedGuiltCopy() {
        XCTAssertTrue(GuidancePauseSettings.containsBannedGuilt("暫停會錯過命運"))
        XCTAssertTrue(GuidancePauseSettings.containsBannedGuilt("we miss you tonight"))
        XCTAssertFalse(GuidancePauseSettings.containsBannedGuilt("需要安靜幾天？可以暫停。"))
        XCTAssertFalse(GuidancePauseSettings.containsBannedGuilt(GuidancePauseSettings.pausedWidgetOneLinerZh))
    }

    // MARK: - AC: widget paused state

    func testWidgetPausedPayload() {
        GuidancePauseSettings.lastIdentityLine = "壬水 · 紫微天府"
        _ = GuidancePauseSettings.startPause(days: 3, identityLine: "壬水 · 紫微天府")
        let guidance = DailyGuidance(
            headline: "今日一句",
            body: "body",
            focus: "遷移",
            doList: ["散步"],
            dontList: ["硬撐"],
            categories: [
                .init(id: "career", title: "事業", score: 70, line: "穩步"),
            ],
            invitation: "輕輕",
            dayMasterLabelZh: "壬水",
            dayPillarLabel: "甲子",
            tenGodZh: nil
        )
        let payload = WidgetDailyPublisher.publish(
            guidance: guidance,
            identity: "壬水 · 紫微天府",
            isPremium: false,
            isPaused: true
        )
        XCTAssertTrue(payload.isPaused)
        XCTAssertEqual(payload.identity, "壬水 · 紫微天府")
        XCTAssertTrue(payload.displayOneLiner.contains("暫停"))
        XCTAssertFalse(GuidancePauseSettings.containsBannedGuilt(payload.displayOneLiner))
        XCTAssertTrue(payload.scoreCategories.isEmpty)
    }

    // MARK: - AC: analytics outside core funnel

    func testAnalyticsEventsOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.pauseStarted.rawValue, "pause_started")
        XCTAssertEqual(AnalyticsEvent.pauseEnded.rawValue, "pause_ended")
        XCTAssertEqual(AnalyticsEvent.pauseEarlyResume.rawValue, "pause_early_resume")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pauseStarted))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pauseEnded))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pauseEarlyResume))

        let until = Date().addingTimeInterval(86_400)
        AnalyticsService.shared.trackPauseStarted(days: 3, until: until)
        AnalyticsService.shared.trackPauseEarlyResume()
        AnalyticsService.shared.trackPauseEnded(reason: "early_resume")
        XCTAssertEqual(memory.events.count, 3)
        XCTAssertEqual(memory.events[0].name, "pause_started")
        XCTAssertEqual(memory.events[1].name, "pause_early_resume")
        XCTAssertEqual(memory.events[2].name, "pause_ended")
    }

    // MARK: - AC: pause does not cancel subscription / delete charts

    func testPauseDoesNotTouchSubscriptionOrCharts() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let model = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Models/GuidancePause.swift"),
            encoding: .utf8
        )
        XCTAssertFalse(model.contains("EntitlementStore"))
        XCTAssertFalse(model.contains("StoreKit"))
        XCTAssertFalse(model.contains("modelContext.delete"))
        XCTAssertTrue(model.contains("暫停每日指引"))
    }

    func testProfileWiresPauseControls() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let profile = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/ProfileView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(profile.contains("profile.guidancePause"))
        XCTAssertTrue(profile.contains("GuidancePauseSheet"))
        XCTAssertTrue(profile.contains("trackPauseStarted"))
        XCTAssertTrue(profile.contains("trackPauseEarlyResume"))
    }
}
