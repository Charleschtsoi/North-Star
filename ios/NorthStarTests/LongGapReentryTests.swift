import XCTest
@testable import NorthStar

/// NS-71 — Retention long-gap episodic re-entry (≥14 quiet days).
@MainActor
final class LongGapReentryTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!
    private let suiteName = "northstar.tests.longGapReentry"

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

    // MARK: - AC: detect long gap (≥14), distinct from NS-65

    func testLongGapDefaultThresholdFourteenDays() {
        XCTAssertEqual(ReentryPolicy.longGapDays, 14)
        XCTAssertEqual(ReentryPolicy.shortGapDays, 2)
        XCTAssertNotEqual(ReentryPolicy.longGapDays, ReentryPolicy.shortGapDays)
    }

    func testBandShortVsLongGap() {
        XCTAssertEqual(ReentryPolicy.band(gapDays: 1), .none)
        XCTAssertEqual(ReentryPolicy.band(gapDays: 2), .shortGap)
        XCTAssertEqual(ReentryPolicy.band(gapDays: 6), .shortGap)
        // NS-139 — mid-quiet occupies default [7, 13] between short and long.
        XCTAssertEqual(ReentryPolicy.band(gapDays: 7), .midQuiet)
        XCTAssertEqual(ReentryPolicy.band(gapDays: 13), .midQuiet)
        XCTAssertEqual(ReentryPolicy.band(gapDays: 14), .longGap)
        XCTAssertEqual(ReentryPolicy.band(gapDays: 40), .longGap)
    }

    func testConfigurableLongGapThreshold() {
        // With default midQuietMin=7, an 11-day gap is mid-quiet until long fires.
        XCTAssertEqual(
            ReentryPolicy.shouldShow(
                lastOpenDayKey: "2026-09-20",
                todayKey: "2026-10-01",
                alreadyShownForReturnDay: nil,
                longGapDays: 20
            ),
            .midQuiet,
            "11-day gap with long threshold 20 is mid-quiet (NS-139)"
        )
        XCTAssertEqual(
            ReentryPolicy.shouldShow(
                lastOpenDayKey: "2026-09-20",
                todayKey: "2026-10-11",
                alreadyShownForReturnDay: nil,
                longGapDays: 20
            ),
            .longGap
        )
    }

    func testOncePerReturnDay() {
        XCTAssertEqual(
            ReentryPolicy.shouldShow(
                lastOpenDayKey: "2026-09-01",
                todayKey: "2026-10-18",
                alreadyShownForReturnDay: nil
            ),
            .longGap
        )
        XCTAssertEqual(
            ReentryPolicy.shouldShow(
                lastOpenDayKey: "2026-09-01",
                todayKey: "2026-10-18",
                alreadyShownForReturnDay: "2026-10-18"
            ),
            .none
        )
    }

    // MARK: - AC: Pause ended routes to NS-124 Pause-resume (not long/short gap)

    func testPauseEndedPrefersPauseResumeOverLongGap() {
        // NS-124 — intentional Pause resume supersedes NS-65 / NS-71 for that open.
        XCTAssertEqual(
            ReentryPolicy.band(gapDays: 20, pendingPauseWelcome: true),
            .pauseResume
        )
        XCTAssertEqual(
            ReentryPolicy.band(gapDays: 5, pendingPauseWelcome: true),
            .pauseResume
        )
        XCTAssertEqual(
            ReentryPolicy.band(gapDays: nil, pendingPauseWelcome: true),
            .pauseResume
        )
        // Accidental quiet gaps (no Pause flag) still use long/short bands.
        XCTAssertEqual(
            ReentryPolicy.band(gapDays: 20, pendingPauseWelcome: false),
            .longGap
        )
        XCTAssertEqual(
            ReentryPolicy.band(gapDays: 5, pendingPauseWelcome: false),
            .shortGap
        )
    }

    // MARK: - AC: content — identity + welcome; omit catch-up bullets; no FOMO

    func testLongGapContentOmitsCatchUpBulletsAndBannedFOMO() {
        let guidance = DailyGuidance(
            headline: "今天先安頓自己，再靠近別人。",
            body: "把節奏放慢一點。",
            focus: "安頓",
            doList: ["散步"],
            dontList: ["硬撐"],
            categories: [],
            invitation: "慢慢來",
            dayMasterLabelZh: "壬水",
            dayPillarLabel: "壬午"
        )
        let content = LongGapReentryCopy.build(
            identityLine: "壬水 · 紫微天府",
            guidance: guidance,
            silenceDays: 21,
            returnDayKey: "2026-10-18",
            lastAvailableDayKey: "2026-09-27"
        )
        XCTAssertEqual(content.identityLine, "壬水 · 紫微天府")
        XCTAssertTrue(content.welcome.contains("離開多久都沒關係") || content.welcome.contains("今天"))
        XCTAssertEqual(content.todaySummary, guidance.headline)
        XCTAssertEqual(content.lastAvailableDayKey, "2026-09-27")
        // Mirror NS-65 WelcomeBackContent.highlights — long-gap has no bullet list field.
        let mirror = Mirror(reflecting: content)
        let labels = mirror.children.compactMap(\.label)
        XCTAssertFalse(labels.contains("highlights"))
        let blob = [content.identityLine, content.welcome, content.todaySummary].joined()
        XCTAssertFalse(LongGapReentryCopy.containsBanned(blob))
        for fragment in LongGapReentryCopy.bannedFragments where !fragment.allSatisfy(\.isASCII) {
            XCTAssertFalse(blob.contains(fragment))
        }
    }

    // MARK: - AC: analytics

    func testAnalyticsLongGapShownAndContinue() {
        AnalyticsService.shared.trackLongGapReentryShown(silenceDays: 21)
        AnalyticsService.shared.trackLongGapReentryContinue(silenceDays: 21)
        XCTAssertEqual(memory.count(of: .longGapReentryShown), 1)
        XCTAssertEqual(memory.count(of: .longGapReentryContinue), 1)
        XCTAssertEqual(memory.events.first?.properties["silence_days"], "21")
        XCTAssertEqual(memory.events.first?.properties["threshold"], "14")
        XCTAssertEqual(memory.events.last?.properties["destination"], "daily")
        XCTAssertEqual(AnalyticsEvent.longGapReentryShown.rawValue, "long_gap_reentry_shown")
        XCTAssertEqual(AnalyticsEvent.longGapReentryContinue.rawValue, "long_gap_reentry_continue")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.longGapReentryShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.longGapReentryContinue))
    }

    // MARK: - AC: wiring / no paywall / no red streak chrome

    func testRootViewWiresLongGapSheetAndOmitsPaywallChrome() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let rootView = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/RootView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(rootView.contains("LongGapReentrySheet"))
        XCTAssertTrue(rootView.contains("evaluateReentry"))
        XCTAssertTrue(rootView.contains("ReentryPolicy.evaluate"))
        XCTAssertTrue(rootView.contains("trackLongGapReentryShown"))
        XCTAssertTrue(rootView.contains("trackLongGapReentryContinue"))
        XCTAssertTrue(rootView.contains("navigation.selectedTab = .daily"))
        XCTAssertFalse(rootView.contains("SoftPaywall"))
        XCTAssertFalse(rootView.contains("paywallView"))

        let sheet = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/LongGapReentrySheet.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(sheet.contains("longGapReentry.primaryCTA"))
        XCTAssertTrue(sheet.contains("longGapReentry.secondaryCTA"))
        XCTAssertTrue(sheet.contains("想回顧最近一次") || sheet.contains("secondaryCTA"))
        XCTAssertTrue(sheet.contains("NorthStarPrimaryButtonStyle"))
        XCTAssertFalse(sheet.contains("northStarCinnabar"))
        XCTAssertFalse(sheet.contains("highlights"))
        XCTAssertFalse(sheet.contains("斷簽"))
        XCTAssertFalse(sheet.contains("破功"))
        XCTAssertFalse(sheet.contains("錯過運勢"))
    }
}
