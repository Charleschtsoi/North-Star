import XCTest
@testable import NorthStar

/// NS-155 — same-morning mid-ritual 「接著剛才」 resume.
final class MorningMidResumeTests: XCTestCase {

    private var defaults: UserDefaults!
    private var suite: String!

    override func setUp() {
        super.setUp()
        suite = "northstar.tests.morningMidResume.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        if let suite {
            defaults?.removePersistentDomain(forName: suite)
        }
        defaults = nil
        suite = nil
        super.tearDown()
    }

    // MARK: - AC: persist phase + scroll_y + updated_at

    func testPersistsPhaseScrollAndUpdatedAt() {
        let day = "2026-12-30"
        MorningMidResume.save(
            dayKey: day,
            phase: .stageB,
            scrollY: 240,
            at: Date(timeIntervalSince1970: 1_700_000_000),
            defaults: defaults
        )
        let snap = MorningMidResume.load(dayKey: day, defaults: defaults)
        XCTAssertEqual(snap?.phase, .stageB)
        XCTAssertEqual(snap?.scrollY, 240)
        XCTAssertEqual(snap?.updatedAt, 1_700_000_000)

        MorningMidResume.save(dayKey: day, phase: .stageA, defaults: defaults)
        XCTAssertEqual(MorningMidResume.load(dayKey: day, defaults: defaults)?.phase, .stageA)

        MorningMidResume.save(dayKey: day, phase: .complete, defaults: defaults)
        XCTAssertEqual(MorningMidResume.load(dayKey: day, defaults: defaults)?.phase, .complete)
    }

    // MARK: - AC: appear resolve

    func testResumeStageBShowsChipPath() {
        let day = "2026-12-30"
        MorningMidResume.save(dayKey: day, phase: .stageB, scrollY: 120, defaults: defaults)

        let decision = MorningMidResume.resolveAppear(
            dayKey: day,
            ritualComplete: false,
            stagingEnabled: true,
            inMorningWindow: true,
            hasOpenedToday: true,
            defaults: defaults
        )
        XCTAssertEqual(decision, .resumeStageB(scrollY: 120))
        XCTAssertTrue(
            MorningMidResume.shouldShowResumeChip(
                decision: decision,
                ritualComplete: false,
                dayKey: day,
                defaults: defaults
            )
        )
        XCTAssertFalse(MorningMidResume.shouldPlayInkSettle(decision: decision))
    }

    func testStageAOnlyResumeStaysStageAWithoutChip() {
        let day = "2026-12-30"
        MorningMidResume.save(dayKey: day, phase: .stageA, defaults: defaults)

        let decision = MorningMidResume.resolveAppear(
            dayKey: day,
            ritualComplete: false,
            stagingEnabled: true,
            inMorningWindow: true,
            hasOpenedToday: true,
            defaults: defaults
        )
        XCTAssertEqual(decision, .resumeStageA)
        XCTAssertFalse(
            MorningMidResume.shouldShowResumeChip(
                decision: decision,
                ritualComplete: false,
                dayKey: day,
                defaults: defaults
            )
        )
        XCTAssertFalse(MorningMidResume.shouldPlayInkSettle(decision: decision))
    }

    func testCompleteNeverShowsResumeChip() {
        let day = "2026-12-30"
        MorningMidResume.save(dayKey: day, phase: .stageB, defaults: defaults)

        let decision = MorningMidResume.resolveAppear(
            dayKey: day,
            ritualComplete: true,
            stagingEnabled: true,
            inMorningWindow: true,
            hasOpenedToday: true,
            defaults: defaults
        )
        XCTAssertEqual(decision, .completed)
        XCTAssertFalse(
            MorningMidResume.shouldShowResumeChip(
                decision: decision,
                ritualComplete: true,
                dayKey: day,
                defaults: defaults
            )
        )
        XCTAssertEqual(
            MorningMidResume.load(dayKey: day, defaults: defaults)?.phase,
            .complete
        )
    }

    func testFirstStageAPlaysSettle() {
        let day = "2026-12-30"
        let decision = MorningMidResume.resolveAppear(
            dayKey: day,
            ritualComplete: false,
            stagingEnabled: true,
            inMorningWindow: true,
            hasOpenedToday: false,
            defaults: defaults
        )
        XCTAssertEqual(decision, .firstStageA)
        XCTAssertTrue(MorningMidResume.shouldPlayInkSettle(decision: decision))
    }

    // MARK: - AC: day rollover clears

    func testClearDropsResumeState() {
        let day = "2026-12-29"
        MorningMidResume.save(dayKey: day, phase: .stageB, scrollY: 10, defaults: defaults)
        MorningMidResume.markChipDismissed(dayKey: day, defaults: defaults)
        MorningMidResume.clear(dayKey: day, defaults: defaults)
        XCTAssertNil(MorningMidResume.load(dayKey: day, defaults: defaults))
        XCTAssertFalse(MorningMidResume.didDismissChip(dayKey: day, defaults: defaults))
    }

    // MARK: - AC: agency copy + chip fade

    func testCopyIsAgencyAndBansGuilt() {
        XCTAssertEqual(MorningMidResume.Copy.chipZh, "接著剛才")
        XCTAssertEqual(MorningMidResume.chipAutoFadeSeconds, 4.0)
        XCTAssertFalse(MorningMidResume.containsBannedCopy(MorningMidResume.Copy.chipZh))
        XCTAssertFalse(MorningMidResume.containsBannedCopy(MorningMidResume.Copy.chipHintZh))

        XCTAssertTrue(MorningMidResume.containsBannedCopy("你中斷了"))
        XCTAssertTrue(MorningMidResume.containsBannedCopy("未完成運勢"))
        XCTAssertTrue(MorningMidResume.containsBannedCopy("回來補課"))
        XCTAssertTrue(MorningMidResume.containsBannedCopy("streak freeze"))
    }

    func testChipDismissLatch() {
        let day = "2026-12-30"
        MorningMidResume.save(dayKey: day, phase: .stageB, defaults: defaults)
        let decision = MorningMidResume.AppearDecision.resumeStageB(scrollY: nil)
        XCTAssertTrue(
            MorningMidResume.shouldShowResumeChip(
                decision: decision,
                ritualComplete: false,
                dayKey: day,
                defaults: defaults
            )
        )
        MorningMidResume.markChipDismissed(dayKey: day, defaults: defaults)
        XCTAssertFalse(
            MorningMidResume.shouldShowResumeChip(
                decision: decision,
                ritualComplete: false,
                dayKey: day,
                defaults: defaults
            )
        )
    }

    // MARK: - AC: analytics names

    func testAnalyticsEventNames() {
        XCTAssertEqual(MorningMidResume.resumeEvent, "morning_mid_resume")
        XCTAssertEqual(MorningMidResume.dismissEvent, "morning_mid_resume_dismiss")
    }
}
