import XCTest
@testable import NorthStar

/// NS-127 — consecutive-day soft bridge 「昨日已收 · 今日新氣」 (no streak).
final class MorningConsecutiveBridgeTests: XCTestCase {

    private var defaults: UserDefaults!
    private var suite: String!
    private var calendar: Calendar!

    override func setUp() {
        super.setUp()
        suite = "northstar.tests.morningBridge.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
    }

    override func tearDown() {
        if let suite {
            defaults?.removePersistentDomain(forName: suite)
        }
        defaults = nil
        suite = nil
        calendar = nil
        super.tearDown()
    }

    // MARK: - AC: trigger when yesterday complete + today fresh

    func testShowsWhenYesterdayCompleteAndTodayFresh() {
        XCTAssertTrue(
            MorningConsecutiveBridge.shouldShow(
                yesterdayComplete: true,
                todayComplete: false,
                todayKey: "2026-12-02",
                lastOpenDayKey: "2026-12-01",
                reentryClaimedDay: nil,
                pendingPauseWelcome: false,
                bridgeShownDay: nil,
                calendar: calendar
            )
        )
    }

    func testDoesNotShowWhenYesterdayIncomplete() {
        XCTAssertFalse(
            MorningConsecutiveBridge.shouldShow(
                yesterdayComplete: false,
                todayComplete: false,
                todayKey: "2026-12-02",
                lastOpenDayKey: "2026-12-01",
                reentryClaimedDay: nil,
                pendingPauseWelcome: false,
                bridgeShownDay: nil,
                calendar: calendar
            )
        )
    }

    // MARK: - AC: NS-98 same-day complete wins

    func testDoesNotShowWhenTodayAlreadyComplete() {
        XCTAssertFalse(
            MorningConsecutiveBridge.shouldShow(
                yesterdayComplete: true,
                todayComplete: true,
                todayKey: "2026-12-02",
                lastOpenDayKey: "2026-12-02",
                reentryClaimedDay: nil,
                pendingPauseWelcome: false,
                bridgeShownDay: nil,
                calendar: calendar
            )
        )
    }

    // MARK: - AC: gap ≥2 → NS-65/71 win

    func testDoesNotShowWhenGapAtLeastTwoDays() {
        XCTAssertFalse(
            MorningConsecutiveBridge.shouldShow(
                yesterdayComplete: true,
                todayComplete: false,
                todayKey: "2026-12-02",
                lastOpenDayKey: "2026-11-29",
                reentryClaimedDay: nil,
                pendingPauseWelcome: false,
                bridgeShownDay: nil,
                calendar: calendar
            )
        )
    }

    // MARK: - AC: NS-124 Pause resume wins

    func testDoesNotShowWhenPauseResumePending() {
        XCTAssertFalse(
            MorningConsecutiveBridge.shouldShow(
                yesterdayComplete: true,
                todayComplete: false,
                todayKey: "2026-12-02",
                lastOpenDayKey: "2026-12-01",
                reentryClaimedDay: nil,
                pendingPauseWelcome: true,
                bridgeShownDay: nil,
                calendar: calendar
            )
        )
    }

    func testDoesNotShowWhenReentryClaimedToday() {
        XCTAssertFalse(
            MorningConsecutiveBridge.shouldShow(
                yesterdayComplete: true,
                todayComplete: false,
                todayKey: "2026-12-02",
                lastOpenDayKey: "2026-12-01",
                reentryClaimedDay: "2026-12-02",
                pendingPauseWelcome: false,
                bridgeShownDay: nil,
                calendar: calendar
            )
        )
    }

    // MARK: - AC: once per day; no streak chrome

    func testOncePerDayOnly() {
        XCTAssertFalse(
            MorningConsecutiveBridge.shouldShow(
                yesterdayComplete: true,
                todayComplete: false,
                todayKey: "2026-12-02",
                lastOpenDayKey: "2026-12-01",
                reentryClaimedDay: nil,
                pendingPauseWelcome: false,
                bridgeShownDay: "2026-12-02",
                calendar: calendar
            )
        )
    }

    func testMarkShownPersistsDayKeyNotStreakInteger() {
        MorningConsecutiveBridge.markShown(forDay: "2026-12-02", defaults: defaults)
        XCTAssertEqual(MorningConsecutiveBridge.shownDay(defaults: defaults), "2026-12-02")
        // Analytics props are boolean / day_key only — never streak length.
        let props = MorningConsecutiveBridge.analyticsProps(dayKey: "2026-12-02")
        XCTAssertEqual(props["shown"], "true")
        XCTAssertEqual(props["day_key"], "2026-12-02")
        XCTAssertNil(props["streak"])
        XCTAssertNil(props["streak_days"])
        XCTAssertNil(props["count"])
    }

    func testCopyHasNoBannedStreakOrChainLanguage() {
        let zh = MorningConsecutiveBridgeCopy.lineZh
        let en = MorningConsecutiveBridgeCopy.lineEn
        XCTAssertEqual(zh, "昨日已收 · 今日新氣")
        XCTAssertFalse(MorningConsecutiveBridgeCopy.containsBanned(zh))
        XCTAssertFalse(MorningConsecutiveBridgeCopy.containsBanned(en))
        for fragment in MorningConsecutiveBridge.bannedUIFragments {
            XCTAssertFalse(zh.lowercased().contains(fragment.lowercased()), fragment)
            XCTAssertFalse(en.lowercased().contains(fragment.lowercased()), fragment)
        }
    }

    func testPreviousDayKeyAndAutoClearContract() {
        XCTAssertEqual(
            MorningConsecutiveBridge.previousDayKey(todayKey: "2026-12-02", calendar: calendar),
            "2026-12-01"
        )
        XCTAssertEqual(MorningConsecutiveBridge.autoClearSeconds, 2.0)
        XCTAssertEqual(
            MorningConsecutiveBridge.analyticsEventName,
            "morning_consecutive_bridge_shown"
        )
    }

    func testEvaluateUsesPersistedCompleteFlags() {
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 9))!
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let yKey = MorningRitualStore.dayKey(for: yesterday, calendar: calendar)
        defaults.set(true, forKey: "northstar.morningRitual.complete." + yKey)
        defaults.set(yKey, forKey: WelcomeBackPolicy.lastDailyOpenDayKey)

        XCTAssertTrue(
            MorningConsecutiveBridge.evaluate(
                now: today,
                pendingPauseWelcome: false,
                defaults: defaults,
                calendar: calendar
            )
        )

        // Today complete → NS-98 path.
        let tKey = MorningRitualStore.dayKey(for: today, calendar: calendar)
        defaults.set(true, forKey: "northstar.morningRitual.complete." + tKey)
        XCTAssertFalse(
            MorningConsecutiveBridge.evaluate(
                now: today,
                pendingPauseWelcome: false,
                defaults: defaults,
                calendar: calendar
            )
        )
    }

    func testDailyHomeWiresBridgeAndRootClaimsReentry() {
        let daily = try! String(
            contentsOfFile: Self.repoPath("ios/NorthStar/Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("considerConsecutiveBridge"))
        XCTAssertTrue(daily.contains("MorningConsecutiveBridgeView"))
        XCTAssertTrue(daily.contains("clearConsecutiveBridgeOnScroll"))
        XCTAssertTrue(daily.contains("trackMorningConsecutiveBridgeShown"))

        let root = try! String(
            contentsOfFile: Self.repoPath("ios/NorthStar/Views/RootView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(root.contains("MorningConsecutiveBridge.markReentryClaimed"))

        let view = try! String(
            contentsOfFile: Self.repoPath(
                "ios/NorthStar/Views/MorningConsecutiveBridgeView.swift"
            ),
            encoding: .utf8
        )
        XCTAssertTrue(view.contains("MorningConsecutiveBridgeCopy"))
        XCTAssertTrue(view.contains("morningBridge.line"))
        XCTAssertTrue(view.contains("autoClearSeconds"))
    }

    private static func repoPath(_ relative: String) -> String {
        let thisFile = URL(fileURLWithPath: #filePath)
        // …/ios/NorthStarTests/This.swift → repo root is two levels up from ios/
        let repo = thisFile
            .deletingLastPathComponent() // NorthStarTests
            .deletingLastPathComponent() // ios
            .deletingLastPathComponent() // repo
        return repo.appendingPathComponent(relative).path
    }
}
