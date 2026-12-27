import XCTest
@testable import NorthStar

/// NS-152 — Retention 「節氣新氣」 solar-term soft re-invite.
@MainActor
final class JieQiReinviteTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!
    private let suiteName = "northstar.tests.jieqiReinvite"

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

    // MARK: - AC: newSolarTermSinceLastOpen via NS-06

    func testDetectsNewSolarTermSinceLastOpen() {
        // 立春 2026 ≈ Feb 4; 雨水 ≈ Feb 18–19 midpoint of 立春→驚蟄.
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let before = cal.date(from: DateComponents(year: 2026, month: 2, day: 10, hour: 12))!
        let after = cal.date(from: DateComponents(year: 2026, month: 2, day: 25, hour: 12))!
        let crossed = JieQiReinvitePolicy.newSolarTermSinceLastOpen(
            lastOpenAt: before,
            now: after,
            calendar: cal
        )
        XCTAssertNotNil(crossed)
        XCTAssertFalse(crossed!.nameZh.isEmpty)

        let same = JieQiReinvitePolicy.newSolarTermSinceLastOpen(
            lastOpenAt: after,
            now: after.addingTimeInterval(3600),
            calendar: cal
        )
        XCTAssertNil(same)
    }

    func testJieQiCalendarNamesCoverTwentyFour() {
        XCTAssertEqual(JieQiCalendar.namesZh.count, 24)
        XCTAssertEqual(JieQiCalendar.namesZh[3], "立春")
        XCTAssertEqual(JieQiCalendar.namesZh[4], "雨水")
        XCTAssertEqual(JieQiCalendar.nameZh(index: 0), "冬至")
    }

    // MARK: - AC: quiet ≥7 + term crossed; Pause excluded; cap ≤1 / term

    func testEligibilityQuietSevenAndTermCrossed() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let lastOpen = cal.date(from: DateComponents(year: 2026, month: 2, day: 10, hour: 12))!
        let now = cal.date(from: DateComponents(year: 2026, month: 2, day: 25, hour: 12))!
        let result = JieQiReinvitePolicy.evaluate(
            lastOpenDayKey: "2026-02-10",
            todayKey: "2026-02-25",
            lastOpenAt: lastOpen,
            now: now,
            isPaused: false,
            alreadyInvitedTermId: nil,
            quietDays: 7,
            calendar: cal
        )
        XCTAssertTrue(result.eligible)
        XCTAssertEqual(result.reason, "eligible")
        XCTAssertEqual(result.quietDays, 15)
        XCTAssertNotNil(result.term)
    }

    func testNotEligibleWhenQuietBelowThreshold() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let lastOpen = cal.date(from: DateComponents(year: 2026, month: 2, day: 20, hour: 12))!
        let now = cal.date(from: DateComponents(year: 2026, month: 2, day: 25, hour: 12))!
        let result = JieQiReinvitePolicy.evaluate(
            lastOpenDayKey: "2026-02-20",
            todayKey: "2026-02-25",
            lastOpenAt: lastOpen,
            now: now,
            quietDays: 7,
            calendar: cal
        )
        XCTAssertFalse(result.eligible)
        XCTAssertEqual(result.reason, "not_quiet")
    }

    func testPauseUsersExcluded() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let lastOpen = cal.date(from: DateComponents(year: 2026, month: 2, day: 10, hour: 12))!
        let now = cal.date(from: DateComponents(year: 2026, month: 2, day: 25, hour: 12))!
        let result = JieQiReinvitePolicy.evaluate(
            lastOpenDayKey: "2026-02-10",
            todayKey: "2026-02-25",
            lastOpenAt: lastOpen,
            now: now,
            isPaused: true,
            quietDays: 7,
            calendar: cal
        )
        XCTAssertFalse(result.eligible)
        XCTAssertEqual(result.reason, "paused")
    }

    func testCapOneInvitePerTerm() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let lastOpen = cal.date(from: DateComponents(year: 2026, month: 2, day: 10, hour: 12))!
        let now = cal.date(from: DateComponents(year: 2026, month: 2, day: 25, hour: 12))!
        let first = JieQiReinvitePolicy.evaluate(
            lastOpenDayKey: "2026-02-10",
            todayKey: "2026-02-25",
            lastOpenAt: lastOpen,
            now: now,
            quietDays: 7,
            calendar: cal
        )
        XCTAssertTrue(first.eligible)
        let termId = first.term!.termId
        let second = JieQiReinvitePolicy.evaluate(
            lastOpenDayKey: "2026-02-10",
            todayKey: "2026-02-25",
            lastOpenAt: lastOpen,
            now: now,
            alreadyInvitedTermId: termId,
            quietDays: 7,
            calendar: cal
        )
        XCTAssertFalse(second.eligible)
        XCTAssertEqual(second.reason, "already_invited")
    }

    func testNeverStackWithMorningNudge() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let lastOpen = cal.date(from: DateComponents(year: 2026, month: 2, day: 10, hour: 12))!
        let now = cal.date(from: DateComponents(year: 2026, month: 2, day: 25, hour: 12))!
        let result = JieQiReinvitePolicy.evaluate(
            lastOpenDayKey: "2026-02-10",
            todayKey: "2026-02-25",
            lastOpenAt: lastOpen,
            now: now,
            morningNudgeSameDay: true,
            quietDays: 7,
            calendar: cal
        )
        XCTAssertFalse(result.eligible)
        XCTAssertEqual(result.reason, "morning_nudge_stack")
    }

    // MARK: - AC: copy bans + 「{節氣}到了 · 今日新氣」

    func testCopyNamesTermWithoutGuiltOrFear() {
        let term = JieQiCalendar.SolarTermBoundary(
            index: 3,
            minutesSince1900: 0,
            nameZh: "立春",
            termId: "2026-02-04#3"
        )
        let guidance = DailyGuidance(
            headline: "今天先把力氣留給一件小事。",
            body: "把節奏放慢一點。",
            focus: "安頓",
            doList: ["散步"],
            dontList: ["硬撐"],
            categories: [],
            invitation: "慢慢來",
            dayMasterLabelZh: "壬水",
            dayPillarLabel: "壬午"
        )
        let content = JieQiReinviteCopy.build(
            term: term,
            identityLine: "壬水 · 紫微",
            guidance: guidance,
            quietDays: 10,
            language: .zhHant
        )
        XCTAssertEqual(content.headline, "立春到了 · 今日新氣")
        XCTAssertTrue(content.calmLine.contains("立春"))
        XCTAssertFalse(JieQiReinviteCopy.containsBanned(content.headline))
        XCTAssertFalse(JieQiReinviteCopy.containsBanned(content.calmLine))
        XCTAssertEqual(JieQiReinviteCopy.string(JieQiReinviteCopy.Keys.title), "節氣新氣")
        XCTAssertEqual(JieQiReinviteCopy.string(JieQiReinviteCopy.Keys.primaryCTA), "今日指引")
        XCTAssertTrue(JieQiReinviteCopy.containsBanned("你已離開 10 天"))
        XCTAssertTrue(JieQiReinviteCopy.containsBanned("斷簽"))
        XCTAssertTrue(JieQiReinviteCopy.containsBanned("大凶"))
        XCTAssertTrue(JieQiReinviteCopy.containsBanned("訂閱才能"))
    }

    func testPreferJieQiOverGapBands() {
        XCTAssertTrue(JieQiReinvitePolicy.preferOverGapBand(.midQuiet))
        XCTAssertTrue(JieQiReinvitePolicy.preferOverGapBand(.longGap))
        XCTAssertTrue(JieQiReinvitePolicy.preferOverGapBand(.shortGap))
        XCTAssertFalse(JieQiReinvitePolicy.preferOverGapBand(.pauseResume))
        XCTAssertFalse(JieQiReinvitePolicy.preferOverGapBand(.none))
    }

    // MARK: - AC: analytics

    func testAnalyticsJieQiReinviteEvents() {
        AnalyticsService.shared.trackJieQiReinviteEligible(termId: "2026-02-18#4", quietDays: 10)
        AnalyticsService.shared.trackJieQiReinviteShown(termId: "2026-02-18#4", quietDays: 10)
        AnalyticsService.shared.trackJieQiReinvitePushSent(termId: "2026-02-18#4")
        AnalyticsService.shared.trackJieQiReinviteOpened(termId: "2026-02-18#4", source: "sheet")
        AnalyticsService.shared.trackJieQiReinviteDismissed(termId: "2026-02-18#4")
        XCTAssertEqual(memory.count(of: .jieqiReinviteEligible), 1)
        XCTAssertEqual(memory.count(of: .jieqiReinviteShown), 1)
        XCTAssertEqual(memory.count(of: .jieqiReinvitePushSent), 1)
        XCTAssertEqual(memory.count(of: .jieqiReinviteOpened), 1)
        XCTAssertEqual(memory.count(of: .jieqiReinviteDismissed), 1)
        XCTAssertEqual(AnalyticsEvent.jieqiReinviteEligible.rawValue, "jieqi_reinvite_eligible")
        XCTAssertEqual(AnalyticsEvent.jieqiReinviteShown.rawValue, "jieqi_reinvite_shown")
        XCTAssertEqual(AnalyticsEvent.jieqiReinvitePushSent.rawValue, "jieqi_reinvite_push_sent")
        XCTAssertEqual(AnalyticsEvent.jieqiReinviteOpened.rawValue, "jieqi_reinvite_opened")
        XCTAssertEqual(AnalyticsEvent.jieqiReinviteDismissed.rawValue, "jieqi_reinvite_dismissed")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.jieqiReinviteShown))
        XCTAssertEqual(AnalyticsEvent.jieqiReinviteShown.titleZh, "顯示節氣新氣")
    }

    // MARK: - AC: wiring

    func testRootViewWiresJieQiSheetPreferOverGap() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let rootView = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/RootView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(rootView.contains("JieQiReinviteSheet"))
        XCTAssertTrue(rootView.contains("presentJieQiReinvite"))
        XCTAssertTrue(rootView.contains("preferOverGapBand"))
        XCTAssertTrue(rootView.contains("trackJieQiReinviteShown"))
        XCTAssertTrue(rootView.contains("trackJieQiReinviteOpened"))
        XCTAssertTrue(rootView.contains("trackJieQiReinviteDismissed"))
        XCTAssertTrue(rootView.contains("band != .pauseResume"))
        XCTAssertFalse(rootView.contains("SoftPaywall"))

        let sheet = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/JieQiReinviteSheet.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(sheet.contains("jieqiReinvite.primaryCTA"))
        XCTAssertTrue(sheet.contains("jieqiReinvite.secondaryCTA"))
        XCTAssertTrue(sheet.contains("NorthStarPrimaryButtonStyle"))
        XCTAssertFalse(sheet.contains("northStarCinnabar"))
        XCTAssertFalse(sheet.contains("你已離開"))

        let scheduler = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Services/DailyReminderScheduler.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(scheduler.contains("jieqiReinviteNotificationID"))
        XCTAssertTrue(scheduler.contains("enqueueJieQiReinvite"))
        XCTAssertTrue(scheduler.contains("jieqiPrefer"))
    }
}
