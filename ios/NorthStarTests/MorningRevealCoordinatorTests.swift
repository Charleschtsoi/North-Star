import XCTest
@testable import NorthStar

/// NS-141 — 「醒神漸顯」 half-awake staged first-open.
final class MorningRevealCoordinatorTests: XCTestCase {

    private var defaults: UserDefaults!
    private var suite: String!

    override func setUp() {
        super.setUp()
        suite = "northstar.tests.morningReveal.\(UUID().uuidString)"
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

    // MARK: - AC: gate = unread + first open + morning window

    func testStagesWhenUnreadFirstOpenInMorningWindow() {
        XCTAssertTrue(
            MorningRevealCoordinator.shouldStage(
                ritualComplete: false,
                hour: 8,
                dayKey: "2026-12-16",
                defaults: defaults
            )
        )
    }

    func testDoesNotStageWhenRitualComplete() {
        XCTAssertFalse(
            MorningRevealCoordinator.shouldStage(
                ritualComplete: true,
                hour: 8,
                dayKey: "2026-12-16",
                defaults: defaults
            )
        )
    }

    func testDoesNotStageOutsideMorningWindow() {
        XCTAssertFalse(
            MorningRevealCoordinator.shouldStage(
                ritualComplete: false,
                hour: 14,
                dayKey: "2026-12-16",
                defaults: defaults
            )
        )
        XCTAssertFalse(
            MorningRevealCoordinator.shouldStage(
                ritualComplete: false,
                hour: 4,
                dayKey: "2026-12-16",
                defaults: defaults
            )
        )
        // Window inclusive through 10:59 → hour 10 ok, 11 not.
        XCTAssertTrue(MorningRevealCoordinator.isInMorningWindow(hour: 5))
        XCTAssertTrue(MorningRevealCoordinator.isInMorningWindow(hour: 10))
        XCTAssertFalse(MorningRevealCoordinator.isInMorningWindow(hour: 11))
    }

    func testDoesNotStageOnSecondOpenSameDay() {
        let day = "2026-12-16"
        XCTAssertTrue(
            MorningRevealCoordinator.beginSession(
                ritualComplete: false,
                hour: 7,
                dayKey: day,
                defaults: defaults
            )
        )
        XCTAssertTrue(MorningRevealCoordinator.hasOpenedToday(dayKey: day, defaults: defaults))
        XCTAssertFalse(
            MorningRevealCoordinator.shouldStage(
                ritualComplete: false,
                hour: 8,
                dayKey: day,
                defaults: defaults
            )
        )
        XCTAssertFalse(
            MorningRevealCoordinator.beginSession(
                ritualComplete: false,
                hour: 8,
                dayKey: day,
                defaults: defaults
            )
        )
    }

    func testToggleOffAlwaysFullLayout() {
        MorningRevealCoordinator.setEnabled(false, defaults: defaults)
        XCTAssertFalse(MorningRevealCoordinator.isEnabled(defaults: defaults))
        XCTAssertFalse(
            MorningRevealCoordinator.shouldStage(
                ritualComplete: false,
                hour: 8,
                dayKey: "2026-12-16",
                defaults: defaults
            )
        )
    }

    func testToggleDefaultsOn() {
        XCTAssertTrue(MorningRevealCoordinator.isEnabled(defaults: defaults))
    }

    // MARK: - AC: completed day never restarts staging (NS-98 path)

    func testCompletedDayNeverStagesEvenInWindow() {
        XCTAssertFalse(
            MorningRevealCoordinator.shouldStage(
                ritualComplete: true,
                hour: 6,
                dayKey: "2026-12-16",
                defaults: defaults
            )
        )
    }

    func testExpandedLatchSkipsStageAOnBeginSession() {
        let day = "2026-12-16"
        MorningRevealCoordinator.markExpanded(dayKey: day, defaults: defaults)
        // Fresh opened latch — simulate first open after expand was already marked.
        XCTAssertFalse(
            MorningRevealCoordinator.beginSession(
                ritualComplete: false,
                hour: 8,
                dayKey: day,
                defaults: defaults
            )
        )
    }

    // MARK: - AC: ink settle respects Reduce Motion

    func testInkSettleRespectsReduceMotion() {
        XCTAssertEqual(
            MorningRevealCoordinator.inkSettleDuration(reduceMotion: true),
            0
        )
        XCTAssertEqual(
            MorningRevealCoordinator.inkSettleDuration(reduceMotion: false),
            MorningRevealCoordinator.inkSettleMaxSeconds
        )
        XCTAssertLessThanOrEqual(
            MorningRevealCoordinator.inkSettleMaxSeconds,
            1.5
        )
    }

    // MARK: - AC: scroll threshold ~50%

    func testScrollExpandThreshold() {
        XCTAssertFalse(
            MorningRevealCoordinator.shouldExpandFromScroll(scrolledAwayFraction: 0.49)
        )
        XCTAssertTrue(
            MorningRevealCoordinator.shouldExpandFromScroll(scrolledAwayFraction: 0.5)
        )
        XCTAssertTrue(
            MorningRevealCoordinator.shouldExpandFromScroll(scrolledAwayFraction: 0.9)
        )
    }

    // MARK: - AC: copy 繁中; no game / streak framing

    func testCopyTraditionalChinesePrimary() {
        XCTAssertEqual(MorningRevealCoordinator.Copy.expandZh, "展開今日")
        XCTAssertEqual(MorningRevealCoordinator.Copy.settingsToggleZh, "醒神漸顯")
        XCTAssertFalse(
            MorningRevealCoordinator.containsBannedCopy(
                MorningRevealCoordinator.Copy.expandZh
            )
        )
        XCTAssertFalse(
            MorningRevealCoordinator.containsBannedCopy(
                MorningRevealCoordinator.Copy.softClusterHintZh
            )
        )
        XCTAssertTrue(
            MorningRevealCoordinator.containsBannedCopy("解鎖更多命運")
        )
        XCTAssertTrue(
            MorningRevealCoordinator.containsBannedCopy("streak unlock")
        )
    }

    // MARK: - AC: analytics event names

    func testAnalyticsEventNames() {
        XCTAssertEqual(
            MorningRevealCoordinator.AnalyticsName.stagedOpen,
            "morning_staged_open"
        )
        XCTAssertEqual(
            MorningRevealCoordinator.AnalyticsName.stageBExpand,
            "morning_stage_b_expand"
        )
        XCTAssertEqual(
            MorningRevealCoordinator.AnalyticsName.stageBScroll,
            "morning_stage_b_scroll"
        )
        XCTAssertEqual(AnalyticsEvent.morningStagedOpen.rawValue, "morning_staged_open")
        XCTAssertEqual(AnalyticsEvent.morningStageBExpand.rawValue, "morning_stage_b_expand")
        XCTAssertEqual(AnalyticsEvent.morningStageBScroll.rawValue, "morning_stage_b_scroll")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningStagedOpen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningStageBExpand))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningStageBScroll))
        XCTAssertEqual(AnalyticsEvent.morningStagedOpen.titleZh, "醒神漸顯開場")
    }
}
