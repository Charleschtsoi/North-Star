import XCTest
@testable import NorthStar

/// NS-124 — post-Pause 「暫停結束」 agency-affirming resume.
@MainActor
final class PauseResumeTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        GuidancePauseSettings.pauseUntil = nil
        GuidancePauseSettings.showPauseResume = false
        GuidancePauseSettings.lastIdentityLine = nil
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        GuidancePauseSettings.pauseUntil = nil
        GuidancePauseSettings.showPauseResume = false
        GuidancePauseSettings.lastIdentityLine = nil
        memory = nil
    }

    // MARK: - AC: pause_until clear → one-shot show_pause_resume

    func testEarlyResumeSetsShowPauseResumeFlag() {
        _ = GuidancePauseSettings.startPause(days: 3)
        XCTAssertTrue(GuidancePauseSettings.isPaused)
        XCTAssertFalse(GuidancePauseSettings.showPauseResume)

        GuidancePauseSettings.resumeEarly()
        XCTAssertFalse(GuidancePauseSettings.isPaused)
        XCTAssertTrue(GuidancePauseSettings.showPauseResume)
        XCTAssertTrue(GuidancePauseSettings.pendingWelcomeAfterPause)
    }

    func testAutoExpirySetsShowPauseResumeFlag() {
        let past = Date().addingTimeInterval(-3600)
        GuidancePauseSettings.pauseUntil = past
        XCTAssertFalse(GuidancePauseSettings.isPaused)

        let consumed = GuidancePauseSettings.consumeAutoExpiryIfNeeded(now: .now)
        XCTAssertTrue(consumed)
        XCTAssertNil(GuidancePauseSettings.pauseUntil)
        XCTAssertTrue(GuidancePauseSettings.showPauseResume)
    }

    func testConsumeClearsOneShotFlag() {
        GuidancePauseSettings.showPauseResume = true
        XCTAssertTrue(GuidancePauseSettings.consumePendingWelcome())
        XCTAssertFalse(GuidancePauseSettings.showPauseResume)
        XCTAssertFalse(GuidancePauseSettings.consumePendingWelcome())
    }

    // MARK: - AC: Pause resume supersedes NS-65 / NS-71

    func testPauseResumeBandSupersedesGapPolicies() {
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
        // Without Pause flag, quiet-gap routing unchanged.
        XCTAssertEqual(ReentryPolicy.band(gapDays: 20, pendingPauseWelcome: false), .longGap)
        XCTAssertEqual(ReentryPolicy.band(gapDays: 5, pendingPauseWelcome: false), .shortGap)
    }

    // MARK: - AC: during Pause — no premature resume sheet

    func testWhilePausedNoResumeFlag() {
        _ = GuidancePauseSettings.startPause(days: 7)
        XCTAssertTrue(GuidancePauseSettings.isPaused)
        XCTAssertFalse(GuidancePauseSettings.showPauseResume)
    }

    // MARK: - AC: copy affirms agency; no shame / FOMO

    func testResumeCopyAffirmsAgencyWithoutGuilt() {
        let content = PauseResumeCopy.build(
            identityLine: "壬水 · 紫微天府",
            guidance: Self.sampleGuidance,
            returnDayKey: "2026-11-29"
        )
        XCTAssertEqual(content.identityLine, "壬水 · 紫微天府")
        XCTAssertTrue(content.welcome.contains("暫停結束了"))
        XCTAssertTrue(content.welcome.contains("今天的指引在這裡"))
        XCTAssertEqual(content.todaySummary, Self.sampleGuidance.headline)
        XCTAssertEqual(
            PauseResumeCopy.string(PauseResumeCopy.Keys.title, language: .zhHant),
            "暫停結束 · 歡迎回來"
        )
        XCTAssertEqual(
            PauseResumeCopy.string(PauseResumeCopy.Keys.primaryCTA, language: .zhHant),
            "今日指引"
        )
        XCTAssertEqual(
            PauseResumeCopy.string(PauseResumeCopy.Keys.secondaryCTA, language: .zhHant),
            "稍後"
        )
        let blob = [content.identityLine, content.welcome, content.todaySummary].joined()
        XCTAssertFalse(PauseResumeCopy.containsBanned(blob))
        for fragment in PauseResumeCopy.bannedFragments where !fragment.allSatisfy(\.isASCII) {
            XCTAssertFalse(blob.contains(fragment), "banned: \(fragment)")
        }
        // No catch-up highlights field.
        let labels = Mirror(reflecting: content).children.compactMap(\.label)
        XCTAssertFalse(labels.contains("highlights"))
    }

    func testEnglishSecondaryCopy() {
        let content = PauseResumeCopy.build(
            identityLine: "壬水",
            guidance: Self.sampleGuidance,
            returnDayKey: "2026-11-29",
            language: .en
        )
        XCTAssertTrue(content.welcome.lowercased().contains("pause ended"))
        XCTAssertEqual(
            PauseResumeCopy.string(PauseResumeCopy.Keys.primaryCTA, language: .en),
            "Today's guidance"
        )
    }

    // MARK: - AC: widget returns to normal today teaser after resume

    func testWidgetPublishAfterResumeUsesNormalFace() {
        _ = GuidancePauseSettings.startPause(days: 3, identityLine: "壬水 · 紫微")
        XCTAssertTrue(GuidancePauseSettings.isPaused)
        let paused = WidgetDailyPublisher.publish(
            guidance: Self.sampleGuidance,
            identity: "壬水 · 紫微",
            isPremium: false,
            isPaused: true,
            trackAnalytics: false
        )
        XCTAssertTrue(paused.isPaused)
        XCTAssertEqual(paused.oneLiner, WidgetDailyCopy.pausedOneLinerZh)

        GuidancePauseSettings.resumeEarly()
        let resumed = WidgetDailyPublisher.publish(
            guidance: Self.sampleGuidance,
            identity: "壬水 · 紫微",
            isPremium: false,
            isPaused: false,
            trackAnalytics: false
        )
        XCTAssertFalse(resumed.isPaused)
        XCTAssertEqual(resumed.oneLiner, Self.sampleGuidance.headline)
        XCTAssertNotEqual(resumed.oneLiner, WidgetDailyCopy.pausedOneLinerZh)
    }

    // MARK: - AC: analytics

    func testPauseResumeAnalyticsHelpers() {
        AnalyticsService.shared.trackPauseResumeShown()
        AnalyticsService.shared.trackPauseResumeContinue()
        AnalyticsService.shared.trackPauseResumeDismiss()
        XCTAssertEqual(memory.count(of: .pauseResumeShown), 1)
        XCTAssertEqual(memory.count(of: .pauseResumeContinue), 1)
        XCTAssertEqual(memory.count(of: .pauseResumeDismiss), 1)
        XCTAssertEqual(AnalyticsEvent.pauseResumeShown.rawValue, "pause_resume_shown")
        XCTAssertEqual(AnalyticsEvent.pauseResumeContinue.rawValue, "pause_resume_continue")
        XCTAssertEqual(AnalyticsEvent.pauseResumeDismiss.rawValue, "pause_resume_dismiss")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pauseResumeShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pauseResumeContinue))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pauseResumeDismiss))
    }

    // MARK: - Wiring

    func testRootViewWiresPauseResumeSheetAndOmitsPaywall() throws {
        let root = try Self.readSource("NorthStar/Views/RootView.swift")
        XCTAssertTrue(root.contains("PauseResumeSheet"))
        XCTAssertTrue(root.contains("presentPauseResume"))
        XCTAssertTrue(root.contains("trackPauseResumeShown"))
        XCTAssertTrue(root.contains("trackPauseResumeContinue"))
        XCTAssertTrue(root.contains("trackPauseResumeDismiss"))
        XCTAssertTrue(root.contains("showPauseResume"))
        XCTAssertTrue(root.contains("!GuidancePauseSettings.isPaused"))
        XCTAssertTrue(root.contains("republishWidgetAfterPause"))
        XCTAssertTrue(root.contains("isPaused: false"))
        XCTAssertFalse(root.contains("SoftPaywall"))
        XCTAssertTrue(root.contains("case .pauseResume:"))
    }

    func testSheetSourceHasAgencyCopyAndNoCinnabar() throws {
        let sheet = try Self.readSource("NorthStar/Views/PauseResumeSheet.swift")
        XCTAssertTrue(sheet.contains("pauseResume.primaryCTA"))
        XCTAssertTrue(sheet.contains("pauseResume.secondaryCTA"))
        XCTAssertTrue(sheet.contains("InkWashBackground"))
        XCTAssertFalse(sheet.contains("northStarCinnabar"))
        XCTAssertFalse(sheet.contains("highlights"))
    }

    // MARK: - Helpers

    private static let sampleGuidance = DailyGuidance(
        headline: "今天把力氣留給真正重要的事。",
        body: "語氣放軟一點。",
        focus: "力氣",
        doList: ["深呼吸"],
        dontList: ["硬撐"],
        categories: [],
        invitation: "慢慢來",
        dayMasterLabelZh: "壬水",
        dayPillarLabel: "壬午"
    )

    private static func readSource(_ relative: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relative), encoding: .utf8)
    }
}
