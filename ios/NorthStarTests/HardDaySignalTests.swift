import XCTest
@testable import NorthStar

/// NS-144 — Daily 「難日天氣」 hard-day composition (useful friction, never cruelty).
@MainActor
final class HardDaySignalTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    // MARK: - AC: HardDaySignal thresholds (≥2 low meters OR primary 忌)

    func testLowBandThresholdsMatchWeatherBands() {
        XCTAssertEqual(DailyWeatherBand.from(score: 54), .rest)
        XCTAssertEqual(DailyWeatherBand.from(score: 55), .ease)
        XCTAssertEqual(DailyWeatherBand.from(score: 64), .ease)
        XCTAssertEqual(DailyWeatherBand.from(score: 65), .steady)
        XCTAssertTrue(HardDaySignal.lowBands.contains(.ease))
        XCTAssertTrue(HardDaySignal.lowBands.contains(.rest))
        XCTAssertFalse(HardDaySignal.lowBands.contains(.open))
        XCTAssertFalse(HardDaySignal.lowBands.contains(.steady))
        XCTAssertEqual(HardDaySignal.lowMeterMinimum, 2)
    }

    func testTwoLowMetersAloneTriggersHardDay() {
        let guidance = DailyGuidance(
            headline: "今天偏慢——把力氣留給一件真正重要的事就好。",
            body: "low meters only",
            focus: "自持",
            doList: ["先照顧節奏"],
            dontList: [],
            categories: [
                .init(id: "career", title: "事業", score: 48, line: "緩"),
                .init(id: "love", title: "感情", score: 52, line: "緩"),
                .init(id: "energy", title: "體力", score: 70, line: "穩"),
                .init(id: "mood", title: "心情", score: 72, line: "穩"),
            ]
        )
        let evaluation = HardDaySignal.evaluate(guidance: guidance)
        XCTAssertTrue(evaluation.isHard)
        XCTAssertEqual(evaluation.lowMeterCount, 2)
        XCTAssertFalse(evaluation.hasPrimaryJi)
        XCTAssertEqual(evaluation.trigger, .lowMeters)
    }

    func testPrimaryJiAloneTriggersHardDay() {
        let guidance = HardDaySignal.hardDayFixtures.first { $0.body.contains("hard-ji-only") }!
        let evaluation = HardDaySignal.evaluate(guidance: guidance)
        XCTAssertTrue(evaluation.isHard)
        XCTAssertEqual(evaluation.trigger, .primaryJi)
        XCTAssertTrue(evaluation.hasPrimaryJi)
        XCTAssertLessThan(evaluation.lowMeterCount, HardDaySignal.lowMeterMinimum)
    }

    func testSoftFixturesNeverTriggerHardDay() {
        XCTAssertGreaterThanOrEqual(HardDaySignal.softDayFixtures.count, 5)
        for fixture in HardDaySignal.softDayFixtures {
            XCTAssertFalse(
                HardDaySignal.isHardDay(fixture),
                "soft fixture unexpectedly hard: \(fixture.body)"
            )
            XCTAssertNil(HardDaySignal.composition(from: fixture))
        }
    }

    func testHardFixturesAllTrigger() {
        XCTAssertGreaterThanOrEqual(HardDaySignal.hardDayFixtures.count, 5)
        for fixture in HardDaySignal.hardDayFixtures {
            XCTAssertTrue(
                HardDaySignal.isHardDay(fixture),
                "hard fixture unexpectedly soft: \(fixture.body)"
            )
            XCTAssertNotNil(HardDaySignal.composition(from: fixture))
        }
    }

    // MARK: - AC: layout copy — lead + 可選; ban totalizing doom

    func testCompositionHasLeadAndOptionalMove() {
        let guidance = HardDaySignal.hardDayFixtures[0]
        let composition = HardDaySignal.composition(from: guidance)!
        XCTAssertEqual(composition.weatherLabelZh, "難日天氣")
        XCTAssertEqual(composition.optionalChipZh, "可選")
        XCTAssertFalse(composition.leadZh.isEmpty)
        XCTAssertFalse(composition.optionalMoveZh.isEmpty)
        XCTAssertFalse(HardDaySignal.containsBannedFragment(composition.leadZh))
        XCTAssertFalse(HardDaySignal.containsBannedFragment(composition.optionalMoveZh))
    }

    func testBannedFragmentsCoverCrueltyAndCasino() {
        let banned = HardDaySignal.bannedFragments
        for fragment in ["今天什麼都別做", "大凶", "你注定", "紅警報", "streak-at-risk", "保證獲利"] {
            XCTAssertTrue(banned.contains(fragment), "missing ban: \(fragment)")
        }
        for sample in HardDaySignal.crueltySamples {
            XCTAssertTrue(
                HardDaySignal.containsBannedFragment(sample),
                "cruelty sample not rejected: \(sample)"
            )
        }
        XCTAssertFalse(HardDaySignal.containsBannedFragment("今天偏慢——把力氣留給一件真正重要的事就好。"))
    }

    func testSanitizeReplacesDoomHeadlineWithFallback() {
        let cleaned = HardDaySignal.sanitizeLead("今天什麼都別做，大凶")
        XCTAssertEqual(cleaned, HardDaySignal.SoftCopy.fallbackLeadZh)
        XCTAssertFalse(cleaned.contains("大凶"))
        XCTAssertFalse(cleaned.contains("今天什麼都別做"))
    }

    // MARK: - AC: muted chrome helper (never red-alert)

    func testMeterOpacityMutesLowBandsOnHardDay() {
        let softFocus = HardDaySignal.meterOpacity(for: .rest, isHardDay: false, isFocus: true)
        let hardFocus = HardDaySignal.meterOpacity(for: .rest, isHardDay: true, isFocus: true)
        let hardOther = HardDaySignal.meterOpacity(for: .ease, isHardDay: true, isFocus: false)
        XCTAssertGreaterThan(softFocus, hardFocus)
        XCTAssertLessThan(hardOther, hardFocus)
        XCTAssertGreaterThan(hardOther, 0)
    }

    // MARK: - AC: analytics outside coreFunnel

    func testAnalyticsHardDayEventsOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.dailyHardDayShown.rawValue, "daily_hard_day_shown")
        XCTAssertEqual(
            AnalyticsEvent.dailyHardDayOptionalMoveTapped.rawValue,
            "daily_hard_day_optional_move_tapped"
        )
        XCTAssertEqual(AnalyticsEvent.dailyHardDayShown.titleZh, "顯示難日天氣")
        XCTAssertEqual(AnalyticsEvent.dailyHardDayOptionalMoveTapped.titleZh, "點擊難日可選")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyHardDayShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyHardDayOptionalMoveTapped))

        AnalyticsService.shared.trackDailyHardDayShown(
            trigger: "both",
            lowMeterCount: 2,
            hasPrimaryJi: true
        )
        AnalyticsService.shared.trackDailyHardDayOptionalMoveTapped(trigger: "both")
        XCTAssertEqual(memory.count(of: .dailyHardDayShown), 1)
        XCTAssertEqual(memory.count(of: .dailyHardDayOptionalMoveTapped), 1)
        XCTAssertEqual(memory.events.first?.properties["trigger"], "both")
        XCTAssertEqual(memory.events.first?.properties["has_primary_ji"], "true")
    }

    // MARK: - AC: approved hard-day pool (friction not cruelty)

    func testApprovedHardDayPoolSizeAndSafety() {
        XCTAssertGreaterThanOrEqual(HardDaySignal.approvedHardDayLeadsZh.count, 5)
        XCTAssertGreaterThanOrEqual(HardDaySignal.approvedHardDayMovesZh.count, 5)
        for line in HardDaySignal.approvedHardDayLeadsZh + HardDaySignal.approvedHardDayMovesZh {
            XCTAssertFalse(HardDaySignal.containsBannedFragment(line), "unsafe approved line: \(line)")
        }
    }

    // MARK: - AC: soft copy constants 繁中

    func testSoftCopyTraditionalChinese() {
        XCTAssertEqual(HardDaySignal.SoftCopy.weatherLabelZh, "難日天氣")
        XCTAssertEqual(HardDaySignal.SoftCopy.optionalChipZh, "可選")
        XCTAssertEqual(HardDaySignal.SoftCopy.provenanceHopZh, "何以如此")
        XCTAssertEqual(HardDaySignal.SoftCopy.freeReadableZh, "免費可讀")
        XCTAssertEqual(HardDaySignal.SoftCopy.mutedNoteZh, "天氣，不是判決")
    }
}
