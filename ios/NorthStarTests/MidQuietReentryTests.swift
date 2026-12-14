import XCTest
@testable import NorthStar

/// NS-139 — Retention mid-quiet 「今天就好」 return (~7–13 quiet days).
@MainActor
final class MidQuietReentryTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!
    private let suiteName = "northstar.tests.midQuietReentry"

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

    // MARK: - AC: mid-quiet band default [7, 13], configurable

    func testMidQuietDefaultBandSevenToThirteen() {
        XCTAssertEqual(ReentryPolicy.midQuietMinDays, 7)
        XCTAssertEqual(ReentryPolicy.midQuietMaxDays, 13)
        XCTAssertEqual(ReentryPolicy.shortGapDays, 2)
        XCTAssertEqual(ReentryPolicy.longGapDays, 14)
        XCTAssertEqual(ReentryPolicy.band(gapDays: 6), .shortGap)
        XCTAssertEqual(ReentryPolicy.band(gapDays: 7), .midQuiet)
        XCTAssertEqual(ReentryPolicy.band(gapDays: 10), .midQuiet)
        XCTAssertEqual(ReentryPolicy.band(gapDays: 13), .midQuiet)
        XCTAssertEqual(ReentryPolicy.band(gapDays: 14), .longGap)
    }

    func testConfigurableMidQuietThreshold() {
        XCTAssertEqual(
            ReentryPolicy.shouldShow(
                lastOpenDayKey: "2026-12-01",
                todayKey: "2026-12-06",
                alreadyShownForReturnDay: nil,
                midQuietMinDays: 8,
                longGapDays: 14
            ),
            .shortGap,
            "5-day gap stays short when midQuietMin is 8"
        )
        XCTAssertEqual(
            ReentryPolicy.shouldShow(
                lastOpenDayKey: "2026-12-01",
                todayKey: "2026-12-10",
                alreadyShownForReturnDay: nil,
                midQuietMinDays: 8,
                longGapDays: 14
            ),
            .midQuiet
        )
        XCTAssertEqual(
            ReentryPolicy.shouldShow(
                lastOpenDayKey: "2026-12-01",
                todayKey: "2026-12-16",
                alreadyShownForReturnDay: nil,
                midQuietMinDays: 8,
                longGapDays: 12
            ),
            .longGap,
            "Raising longGapDays lower bound ends mid-quiet earlier"
        )
    }

    func testOncePerReturnEpisode() {
        XCTAssertEqual(
            ReentryPolicy.shouldShow(
                lastOpenDayKey: "2026-12-01",
                todayKey: "2026-12-10",
                alreadyShownForReturnDay: nil
            ),
            .midQuiet
        )
        XCTAssertEqual(
            ReentryPolicy.shouldShow(
                lastOpenDayKey: "2026-12-01",
                todayKey: "2026-12-10",
                alreadyShownForReturnDay: "2026-12-10"
            ),
            .none
        )
    }

    // MARK: - AC: Pause ended (NS-124) wins over mid-quiet

    func testPauseEndedPrefersPauseResumeOverMidQuiet() {
        XCTAssertEqual(
            ReentryPolicy.band(gapDays: 10, pendingPauseWelcome: true),
            .pauseResume
        )
        XCTAssertEqual(
            ReentryPolicy.band(gapDays: 10, pendingPauseWelcome: false),
            .midQuiet
        )
    }

    // MARK: - AC: welcome copy — no left-N-days / catch-up / long-chapter

    func testMidQuietContentOmitsCatchUpAndBannedAbsenceCopy() {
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
        let content = MidQuietReentryCopy.build(
            identityLine: "壬水 · 紫微天府",
            guidance: guidance,
            silenceDays: 10,
            returnDayKey: "2026-12-14"
        )
        XCTAssertEqual(content.identityLine, "壬水 · 紫微天府")
        XCTAssertEqual(content.welcome, "歡迎回來。今天的指引在這裡。")
        XCTAssertEqual(content.todaySummary, guidance.headline)
        let mirror = Mirror(reflecting: content)
        let labels = mirror.children.compactMap(\.label)
        XCTAssertFalse(labels.contains("highlights"))
        XCTAssertFalse(labels.contains("lastAvailableDayKey"))
        let blob = [content.identityLine, content.welcome, content.todaySummary].joined()
        XCTAssertFalse(MidQuietReentryCopy.containsBanned(blob))
        XCTAssertFalse(blob.contains("你已離開"))
        XCTAssertFalse(blob.contains("新篇章"))
        XCTAssertEqual(
            MidQuietReentryCopy.string(MidQuietReentryCopy.Keys.title),
            "今天就好"
        )
        XCTAssertEqual(
            MidQuietReentryCopy.string(MidQuietReentryCopy.Keys.primaryCTA),
            "今日指引"
        )
        let en = MidQuietReentryCopy.build(
            identityLine: "壬水 · 紫微天府",
            guidance: guidance,
            silenceDays: 10,
            returnDayKey: "2026-12-14",
            language: .en
        )
        XCTAssertEqual(en.welcome, "Welcome back. Today's guidance is here.")
    }

    // MARK: - AC: analytics

    func testAnalyticsMidQuietShownContinueDismiss() {
        AnalyticsService.shared.trackMidQuietReentryShown(silenceDays: 10)
        AnalyticsService.shared.trackMidQuietReentryContinue(silenceDays: 10)
        AnalyticsService.shared.trackMidQuietReentryDismiss()
        XCTAssertEqual(memory.count(of: .midQuietReentryShown), 1)
        XCTAssertEqual(memory.count(of: .midQuietReentryContinue), 1)
        XCTAssertEqual(memory.count(of: .midQuietReentryDismiss), 1)
        XCTAssertEqual(memory.events.first?.properties["silence_days"], "10")
        XCTAssertEqual(memory.events.first?.properties["band_min"], "7")
        XCTAssertEqual(memory.events.first?.properties["band_max"], "13")
        XCTAssertEqual(memory.events[1].properties["destination"], "daily")
        XCTAssertEqual(AnalyticsEvent.midQuietReentryShown.rawValue, "mid_quiet_reentry_shown")
        XCTAssertEqual(AnalyticsEvent.midQuietReentryContinue.rawValue, "mid_quiet_reentry_continue")
        XCTAssertEqual(AnalyticsEvent.midQuietReentryDismiss.rawValue, "mid_quiet_reentry_dismiss")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.midQuietReentryShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.midQuietReentryContinue))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.midQuietReentryDismiss))
    }

    // MARK: - AC: wiring / no paywall / no catch-up / no long-chapter framing

    func testRootViewWiresMidQuietSheetAndOmitsPaywallCatchUp() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let rootView = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/RootView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(rootView.contains("MidQuietReentrySheet"))
        XCTAssertTrue(rootView.contains("case .midQuiet:"))
        XCTAssertTrue(rootView.contains("presentMidQuiet"))
        XCTAssertTrue(rootView.contains("trackMidQuietReentryShown"))
        XCTAssertTrue(rootView.contains("trackMidQuietReentryContinue"))
        XCTAssertTrue(rootView.contains("trackMidQuietReentryDismiss"))
        XCTAssertTrue(rootView.contains("navigation.selectedTab = .daily"))
        XCTAssertFalse(rootView.contains("SoftPaywall"))

        let sheet = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/MidQuietReentrySheet.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(sheet.contains("midQuietReentry.primaryCTA"))
        XCTAssertTrue(sheet.contains("midQuietReentry.secondaryCTA"))
        XCTAssertTrue(sheet.contains("NorthStarPrimaryButtonStyle"))
        XCTAssertFalse(sheet.contains("northStarCinnabar"))
        XCTAssertFalse(sheet.contains("highlights"))
        XCTAssertFalse(sheet.contains("lastCard"))
        XCTAssertFalse(sheet.contains("你已離開"))
        XCTAssertFalse(sheet.contains("新篇章"))

        let model = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Models/MidQuietReentry.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(model.contains("歡迎回來。今天的指引在這裡。"))
        XCTAssertTrue(model.contains("今天就好"))
        XCTAssertFalse(model.contains("離開多久都沒關係"))
    }
}
