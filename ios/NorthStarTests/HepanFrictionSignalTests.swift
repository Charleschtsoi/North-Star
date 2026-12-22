import XCTest
@testable import NorthStar

/// NS-147 — 合盤 「難處天氣」 friction composition (useful friction, never doom).
@MainActor
final class HepanFrictionSignalTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    // MARK: - AC: HepanFrictionSignal thresholds (≥2 low meters OR primary 沖/刑)

    func testLowBandThresholdsMatchRhythmBands() {
        XCTAssertEqual(HepanRhythmBand.from(score: 49), .practice)
        XCTAssertEqual(HepanRhythmBand.from(score: 50), .notice)
        XCTAssertEqual(HepanRhythmBand.from(score: 69), .notice)
        XCTAssertEqual(HepanRhythmBand.from(score: 70), .smooth)
        XCTAssertTrue(HepanFrictionSignal.lowBands.contains(.notice))
        XCTAssertTrue(HepanFrictionSignal.lowBands.contains(.practice))
        XCTAssertFalse(HepanFrictionSignal.lowBands.contains(.smooth))
        XCTAssertEqual(HepanFrictionSignal.lowMeterMinimum, 2)
    }

    func testBothNoticeMetersTriggersFriction() {
        let evaluation = HepanFrictionSignal.evaluate(baziScore: 55, ziweiScore: 58)
        XCTAssertTrue(evaluation.isFriction)
        XCTAssertEqual(evaluation.lowMeterCount, 2)
        XCTAssertFalse(evaluation.hasPrimaryChongXing)
        XCTAssertEqual(evaluation.trigger, .lowMeters)
    }

    func testOnePracticeAloneTriggersPrimaryChongXing() {
        let evaluation = HepanFrictionSignal.evaluate(baziScore: 40, ziweiScore: 78)
        XCTAssertTrue(evaluation.isFriction)
        XCTAssertEqual(evaluation.trigger, .primaryChongXing)
        XCTAssertTrue(evaluation.hasPrimaryChongXing)
        XCTAssertLessThan(evaluation.lowMeterCount, HepanFrictionSignal.lowMeterMinimum)
    }

    func testEaseFixturesNeverTriggerFriction() {
        XCTAssertGreaterThanOrEqual(HepanFrictionSignal.easeFixtures.count, 5)
        for fixture in HepanFrictionSignal.easeFixtures {
            let compare = HepanFrictionSignal.fixtureCompare(
                bazi: fixture.bazi,
                ziwei: fixture.ziwei,
                summaryZh: fixture.id
            )
            XCTAssertFalse(
                HepanFrictionSignal.isFriction(compare: compare),
                "ease fixture unexpectedly friction: \(fixture.id)"
            )
            XCTAssertNil(
                HepanFrictionSignal.composition(
                    from: compare,
                    lens: .friendship,
                    friendUsername: "qa"
                )
            )
        }
    }

    func testFrictionFixturesAllTrigger() {
        XCTAssertGreaterThanOrEqual(HepanFrictionSignal.frictionFixtures.count, 5)
        for fixture in HepanFrictionSignal.frictionFixtures {
            let compare = HepanFrictionSignal.fixtureCompare(
                bazi: fixture.bazi,
                ziwei: fixture.ziwei,
                summaryZh: fixture.id
            )
            XCTAssertTrue(
                HepanFrictionSignal.isFriction(compare: compare),
                "friction fixture unexpectedly ease: \(fixture.id)"
            )
            XCTAssertNotNil(
                HepanFrictionSignal.composition(
                    from: compare,
                    lens: .friendship,
                    friendUsername: "qa"
                )
            )
        }
    }

    // MARK: - AC: layout copy — lead + 可選; ban doom / fate %

    func testCompositionHasLeadAndOptionalMove() {
        let compare = HepanFrictionSignal.fixtureCompare(bazi: 42, ziwei: 45)
        let composition = HepanFrictionSignal.composition(
            from: compare,
            lens: .friendship,
            friendUsername: "qa"
        )!
        XCTAssertEqual(composition.weatherLabelZh, "難處天氣")
        XCTAssertEqual(composition.optionalChipZh, "可選")
        XCTAssertFalse(composition.leadZh.isEmpty)
        XCTAssertFalse(composition.optionalMoveZh.isEmpty)
        XCTAssertFalse(HepanFrictionSignal.containsBannedFragment(composition.leadZh))
        XCTAssertFalse(HepanFrictionSignal.containsBannedFragment(composition.optionalMoveZh))
    }

    func testBannedFragmentsCoverDoomAndFatePercent() {
        let banned = HepanFrictionSignal.bannedFragments
        XCTAssertTrue(banned.contains("不合"))
        XCTAssertTrue(banned.contains("大凶"))
        XCTAssertTrue(banned.contains("注定分手"))
        XCTAssertTrue(banned.contains("soulmate %"))
        XCTAssertTrue(banned.contains("fate %"))
        for sample in HepanFrictionSignal.doomSamples {
            XCTAssertTrue(
                HepanFrictionSignal.containsBannedFragment(sample),
                "doom sample not banned: \(sample)"
            )
        }
        XCTAssertEqual(
            HepanFrictionSignal.sanitizeLead("你們注定分手，不合婚", lens: .love),
            HepanFrictionSignal.SoftCopy.fallbackLeadZh
        )
    }

    func testFriendshipLensNeverUpgradesToRomanticFatalism() {
        let compare = HepanFrictionSignal.fixtureCompare(bazi: 40, ziwei: 42)
        let friendship = HepanFrictionSignal.composition(
            from: compare,
            lens: .friendship,
            friendUsername: "qa"
        )!
        XCTAssertFalse(HepanFrictionSignal.containsRomanticFatalism(friendship.leadZh))
        XCTAssertFalse(friendship.leadZh.contains("分手"))
        XCTAssertFalse(friendship.optionalMoveZh.contains("分手"))
        // Love lens still bans doom fragments.
        let love = HepanFrictionSignal.composition(
            from: compare,
            lens: .love,
            friendUsername: "qa"
        )!
        XCTAssertFalse(HepanFrictionSignal.containsBannedFragment(love.leadZh))
    }

    func testFrictionCardNeverIncludesBirthOrPeerJiSharebait() {
        let compare = HepanFrictionSignal.fixtureCompare(bazi: 42, ziwei: 45)
        let composition = HepanFrictionSignal.composition(
            from: compare,
            lens: .friendship,
            friendUsername: "secret_peer"
        )!
        XCTAssertFalse(composition.leadZh.contains("出生"))
        XCTAssertFalse(composition.leadZh.contains("忌"))
        XCTAssertFalse(composition.optionalMoveZh.contains("出生"))
        XCTAssertFalse(composition.optionalMoveZh.contains("忌"))
        // SoftCopy surface strings stay birth-free / 忌-free (sharebait ban).
        XCTAssertFalse(HepanFrictionSignal.SoftCopy.weatherLabelZh.contains("出生"))
        XCTAssertFalse(HepanFrictionSignal.SoftCopy.fallbackMoveZh.contains("忌"))
        XCTAssertFalse(HepanFrictionSignal.SoftCopy.freeReadableZh.contains("出生"))
    }

    func testFreeReadableCopyPresent() {
        XCTAssertEqual(HepanFrictionSignal.SoftCopy.freeReadableZh, "免費可讀")
        XCTAssertEqual(HepanFrictionSignal.SoftCopy.mutedNoteZh, "相處天氣，不是判決")
        XCTAssertEqual(HepanFrictionSignal.SoftCopy.provenanceHopZh, "何以如此")
    }

    // MARK: - Analytics

    func testAnalyticsFrictionEventsOutsideCoreFunnel() {
        AnalyticsService.shared.trackHepanFrictionShown(
            trigger: "low_meters",
            lowMeterCount: 2,
            hasPrimaryChongXing: false,
            lens: "友情"
        )
        AnalyticsService.shared.trackHepanFrictionOptionalMoveTapped(
            trigger: "low_meters",
            lens: "友情"
        )
        XCTAssertEqual(memory.count(of: .hepanFrictionShown), 1)
        XCTAssertEqual(memory.count(of: .hepanFrictionOptionalMoveTapped), 1)
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanFrictionShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanFrictionOptionalMoveTapped))
        XCTAssertEqual(AnalyticsEvent.hepanFrictionShown.rawValue, "hepan_friction_shown")
        XCTAssertEqual(
            AnalyticsEvent.hepanFrictionOptionalMoveTapped.rawValue,
            "hepan_friction_optional_move_tapped"
        )
    }
}
