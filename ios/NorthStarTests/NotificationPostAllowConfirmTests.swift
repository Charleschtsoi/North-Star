import XCTest
import UserNotifications
@testable import NorthStar

/// NS-156 — post-Allow 「就這樣提醒你」 + first-send ritual deferral.
@MainActor
final class NotificationPostAllowConfirmTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!
    private let suiteName = "northstar.tests.postAllowConfirm"

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        PostAllowConfirm.resetForTests(defaults: defaults)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        defaults.removePersistentDomain(forName: suiteName)
        memory = nil
        defaults = nil
    }

    // MARK: - AC: show ≤1 once per install, only when authorized

    func testConfirmOnlyWhenAuthorizedAndNotYetShown() {
        XCTAssertTrue(
            PostAllowConfirm.shouldShow(osStatus: .authorized, alreadyShown: false)
        )
        XCTAssertFalse(
            PostAllowConfirm.shouldShow(osStatus: .authorized, alreadyShown: true)
        )
        XCTAssertFalse(
            PostAllowConfirm.shouldShow(osStatus: .provisional, alreadyShown: false)
        )
        XCTAssertFalse(
            PostAllowConfirm.shouldShow(osStatus: .notDetermined, alreadyShown: false)
        )
        XCTAssertFalse(
            PostAllowConfirm.shouldShow(osStatus: .denied, alreadyShown: false),
            "Denied path stays NS-86 Settings recovery — never this sheet"
        )
    }

    func testMarkShownIsIdempotent() {
        XCTAssertFalse(PostAllowConfirm.hasShown(defaults: defaults))
        PostAllowConfirm.markShown(defaults: defaults)
        XCTAssertTrue(PostAllowConfirm.hasShown(defaults: defaults))
        PostAllowConfirm.markShown(defaults: defaults)
        XCTAssertTrue(PostAllowConfirm.hasShown(defaults: defaults))
        XCTAssertFalse(
            PostAllowConfirm.shouldShow(
                osStatus: .authorized,
                defaults: defaults
            )
        )
    }

    // MARK: - AC: first send waits for next ritual (07:05 grant → tomorrow)

    func testGrantAfterRitualClockDefersToTomorrow() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Taipei")!
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 31
        comps.hour = 7
        comps.minute = 5
        let grant = cal.date(from: comps)!

        let eligible = PostAllowConfirm.nextRitualInstant(
            after: grant,
            hour: 7,
            minute: 0,
            timeZoneIANA: "Asia/Taipei"
        )
        XCTAssertEqual(cal.component(.day, from: eligible), 1) // Jan 1
        XCTAssertEqual(cal.component(.month, from: eligible), 1)
        XCTAssertEqual(cal.component(.hour, from: eligible), 7)
        XCTAssertEqual(cal.component(.minute, from: eligible), 0)
    }

    func testGrantBeforeRitualClockKeepsToday() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Taipei")!
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 31
        comps.hour = 7
        comps.minute = 50
        let grant = cal.date(from: comps)!

        let eligible = PostAllowConfirm.nextRitualInstant(
            after: grant,
            hour: 8,
            minute: 0,
            timeZoneIANA: "Asia/Taipei"
        )
        XCTAssertEqual(cal.component(.day, from: eligible), 31)
        XCTAssertEqual(cal.component(.hour, from: eligible), 8)
    }

    func testStampEligibleAtIsIdempotent() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Taipei")!
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 31
        comps.hour = 7
        comps.minute = 5
        let grant = cal.date(from: comps)!

        let first = PostAllowConfirm.stampFirstGuidanceEligibleAtIfNeeded(
            grantTime: grant,
            defaults: defaults,
            hour: 7,
            minute: 0
        )
        let second = PostAllowConfirm.stampFirstGuidanceEligibleAtIfNeeded(
            grantTime: grant.addingTimeInterval(3600),
            defaults: defaults,
            hour: 7,
            minute: 0
        )
        XCTAssertEqual(first, second)
    }

    func testClampFireDateNeverBeforeEligible() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Taipei")!
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 31
        comps.hour = 7
        comps.minute = 5
        let grant = cal.date(from: comps)!
        let eligible = PostAllowConfirm.stampFirstGuidanceEligibleAtIfNeeded(
            grantTime: grant,
            defaults: defaults,
            hour: 7,
            minute: 0
        )
        // Same-morning catch-up candidate (today 07:00 already past).
        comps.hour = 7
        comps.minute = 0
        let pastCandidate = cal.date(from: comps)!
        let clamped = PostAllowConfirm.clampFireDate(
            pastCandidate,
            defaults: defaults,
            hour: 7,
            minute: 0
        )
        XCTAssertGreaterThanOrEqual(clamped, eligible)
        XCTAssertEqual(cal.component(.day, from: clamped), 1)
    }

    // MARK: - AC: copy names benefit + window; no FOMO

    func testCopyNamesBenefitAndWindowWithoutBannedFragments() {
        let resolved = PostAllowConfirmCopy.resolve(
            language: .zhHant,
            windowLabelZh: "08:00"
        )
        XCTAssertEqual(resolved.title, "就這樣提醒你")
        XCTAssertTrue(resolved.body.contains("晨間今日指引"))
        XCTAssertTrue(resolved.body.contains("08:00"))
        XCTAssertEqual(resolved.primaryCTA, "知道了")
        XCTAssertEqual(resolved.secondaryCTA, "調整提醒")
        XCTAssertEqual(resolved.tertiaryCTA, "先不要")
        XCTAssertFalse(PostAllowConfirmCopy.containsBannedFragment(resolved.title))
        XCTAssertFalse(PostAllowConfirmCopy.containsBannedFragment(resolved.body))

        let en = PostAllowConfirmCopy.resolve(language: .en, windowLabelZh: "08:00")
        XCTAssertEqual(en.primaryCTA, "Got it")
        XCTAssertEqual(en.secondaryCTA, "Adjust reminders")
        XCTAssertEqual(en.tertiaryCTA, "Not now")
        XCTAssertTrue(en.body.contains("Morning daily guidance"))
    }

    // MARK: - AC: analytics events

    func testAnalyticsEventNamesAndHelpers() {
        AnalyticsService.shared.trackPushPostAllowConfirmShown(eligibleDayKey: "2027-01-01")
        AnalyticsService.shared.trackPushPostAllowConfirmDismissed()
        AnalyticsService.shared.trackPushPostAllowConfirmOpenPrefs()
        AnalyticsService.shared.trackPushPostAllowConfirmDisableGuidance()

        XCTAssertEqual(memory.count(of: .pushPostAllowConfirmShown), 1)
        XCTAssertEqual(memory.count(of: .pushPostAllowConfirmDismissed), 1)
        XCTAssertEqual(memory.count(of: .pushPostAllowConfirmOpenPrefs), 1)
        XCTAssertEqual(memory.count(of: .pushPostAllowConfirmDisableGuidance), 1)
        XCTAssertEqual(memory.events[0].properties["eligible_day_key"], "2027-01-01")

        XCTAssertEqual(
            AnalyticsEvent.pushPostAllowConfirmShown.rawValue,
            "push_post_allow_confirm_shown"
        )
        XCTAssertEqual(
            AnalyticsEvent.pushPostAllowConfirmDismissed.rawValue,
            "push_post_allow_confirm_dismissed"
        )
        XCTAssertEqual(
            AnalyticsEvent.pushPostAllowConfirmOpenPrefs.rawValue,
            "push_post_allow_confirm_open_prefs"
        )
        XCTAssertEqual(
            AnalyticsEvent.pushPostAllowConfirmDisableGuidance.rawValue,
            "push_post_allow_confirm_disable_guidance"
        )
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushPostAllowConfirmShown))
    }

    // MARK: - AC: source wiring + soft-ask regression

    func testSourceWiringAndSoftAskRegression() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let daily = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("NotificationPostAllowConfirmSheet"))
        XCTAssertTrue(daily.contains("showPostAllowConfirm"))
        XCTAssertTrue(daily.contains("stampFirstGuidanceEligibleAtIfNeeded"))
        XCTAssertTrue(daily.contains("presentPostAllowConfirmIfNeeded"))
        XCTAssertTrue(daily.contains("handlePostAllowGotIt"))
        XCTAssertTrue(daily.contains("handlePostAllowOpenPrefs"))
        XCTAssertTrue(daily.contains("handlePostAllowDisableGuidance"))
        XCTAssertTrue(daily.contains("navigation.selectedTab = .profile"))
        // Soft-ask still gates OS prompt.
        XCTAssertTrue(daily.contains("requestOSAuthorizationFromSoftAsk"))
        XCTAssertTrue(daily.contains("NotificationSoftAskSheet"))

        let scheduler = try String(
            contentsOf: root.appendingPathComponent(
                "NorthStar/Services/DailyReminderScheduler.swift"
            ),
            encoding: .utf8
        )
        XCTAssertTrue(scheduler.contains("PostAllowConfirm.clampFireDate"))
        XCTAssertFalse(scheduler.contains("UNTimeIntervalNotificationTrigger"))

        let sheet = try String(
            contentsOf: root.appendingPathComponent(
                "NorthStar/Views/NotificationPostAllowConfirmSheet.swift"
            ),
            encoding: .utf8
        )
        XCTAssertTrue(sheet.contains("就這樣提醒你") || sheet.contains("PostAllowConfirmCopy"))
        XCTAssertTrue(sheet.contains("知道了"))
        XCTAssertTrue(sheet.contains("調整提醒"))
        XCTAssertTrue(sheet.contains("先不要"))
    }
}
