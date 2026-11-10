import XCTest
@testable import NorthStar

/// NS-105 — 合盤 dual scores as 相處節奏 weather (not fate %).
@MainActor
final class HepanRhythmScoreTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    private func sampleCompare(
        bazi: Int = 78,
        ziwei: Int = 52,
        overall: Int? = nil
    ) -> CompatibilityCompareDTO {
        CompatibilityCompareDTO(
            overallScore: overall ?? (bazi + ziwei) / 2,
            baziScore: bazi,
            ziweiScore: ziwei,
            category: "友情",
            categoryScore: (bazi + ziwei) / 2,
            categories: ["愛情": 70, "友情": 71, "事業夥伴": 69],
            categoryLabels: ["愛情", "友情", "事業夥伴"],
            summaryZh: "八字 \(bazi) · 紫微 \(ziwei)"
        )
    }

    // MARK: - AC: dual weather labels 順暢·留意·可練習 (not fate ring)

    func testBandsMapToSmoothNoticePractice() {
        XCTAssertEqual(HepanRhythmBand.from(score: 80), .smooth)
        XCTAssertEqual(HepanRhythmBand.from(score: 70), .smooth)
        XCTAssertEqual(HepanRhythmBand.from(score: 60), .notice)
        XCTAssertEqual(HepanRhythmBand.from(score: 50), .notice)
        XCTAssertEqual(HepanRhythmBand.from(score: 40), .practice)
        XCTAssertEqual(HepanRhythmBand.smooth.labelZh, "順暢")
        XCTAssertEqual(HepanRhythmBand.notice.labelZh, "留意")
        XCTAssertEqual(HepanRhythmBand.practice.labelZh, "可練習")
        XCTAssertEqual(HepanRhythmBand.smooth.labelEn, "Smooth")
    }

    func testDualMetersAreBaziAndZiweiWeatherNotFateRing() {
        let meters = HepanRhythmScoreMapper.meters(baziScore: 78, ziweiScore: 52)
        XCTAssertEqual(meters.count, 2)
        XCTAssertEqual(meters[0].id, "bazi")
        XCTAssertEqual(meters[0].titleZh, "八字節奏")
        XCTAssertEqual(meters[0].band, .smooth)
        XCTAssertEqual(meters[1].id, "ziwei")
        XCTAssertEqual(meters[1].titleZh, "紫微節奏")
        XCTAssertEqual(meters[1].band, .notice)
        // Scores exist for detail demotion — not as hero labels.
        XCTAssertEqual(meters[0].score, 78)
        XCTAssertEqual(meters[1].score, 52)
    }

    // MARK: - AC: headline + factors as 相處節奏 / 可練習的溝通; ban judgment

    func testPresentationHeadlineAndFactorsPreferAgency() {
        let compare = sampleCompare(bazi: 78, ziwei: 52)
        let presentation = HepanRhythmPresentation.make(
            compare: compare,
            lens: .friendship,
            friendUsername: "alice"
        )
        XCTAssertTrue(presentation.headlineZh.contains("相處節奏") || presentation.headlineZh.contains("友情"))
        XCTAssertFalse(presentation.headlineZh.contains("不合婚"))
        XCTAssertFalse(presentation.headlineZh.contains("大凶"))
        XCTAssertGreaterThanOrEqual(presentation.factorLinesZh.count, 2)
        XCTAssertLessThanOrEqual(presentation.factorLinesZh.count, 4)
        XCTAssertTrue(
            presentation.factorLinesZh.contains { line in
                line.contains("可練習的溝通") || line.contains("相處節奏") || line.contains("交友")
            }
        )
        for line in presentation.factorLinesZh {
            XCTAssertFalse(HepanRhythmScoreMapper.containsBannedFragment(line))
        }
        // Primary copy must not lead with a giant overall % string.
        XCTAssertFalse(presentation.headlineZh.contains("%"))
        XCTAssertFalse(presentation.headlineZh.contains("\(compare.overallScore)"))
    }

    func testCopyBanksBanJudgmentFragments() {
        for fragment in ["不合婚", "大凶", "不宜往來"] {
            XCTAssertTrue(HepanRhythmScoreMapper.bannedFragments.contains(fragment))
        }
        XCTAssertTrue(
            HepanRhythmScoreMapper.preferredAgencyFragments.contains("相處節奏")
        )
        XCTAssertTrue(
            HepanRhythmScoreMapper.preferredAgencyFragments.contains("可練習的溝通")
        )
    }

    // MARK: - AC: numeric overall demoted; never rank friends

    func testOverallNumericIsDemotedToDetailFields() {
        let compare = sampleCompare(bazi: 90, ziwei: 40, overall: 65)
        let presentation = HepanRhythmPresentation.make(
            compare: compare,
            lens: .friendship,
            friendUsername: "bob"
        )
        XCTAssertEqual(presentation.overallScore, 65)
        XCTAssertEqual(presentation.lensScore, 71)
        // Hero headline stays agency — overall lives as a demoted field only.
        XCTAssertFalse(presentation.headlineZh.contains("65"))
        XCTAssertEqual(HepanRhythmScoreCopyBank.detailControlZh, "細節")
    }

    func testFriendsListNeverSortedByOverallScore() {
        struct Stub: Equatable { let name: String; let overall: Int }
        let input = [
            Stub(name: "a", overall: 40),
            Stub(name: "b", overall: 90),
            Stub(name: "c", overall: 10),
        ]
        let listed = HepanRhythmScoreMapper.friendsWithoutScoreRanking(input)
        XCTAssertEqual(listed.map(\.name), ["a", "b", "c"])
        for fragment in HepanRhythmScoreMapper.bannedRankingFragments {
            XCTAssertFalse(fragment.isEmpty)
        }
    }

    // MARK: - AC: lens switch reweights without pass/fail verdict

    func testLensSwitchReweightsWithoutPassFailVerdict() {
        let compare = sampleCompare()
        let friend = HepanRhythmPresentation.make(
            compare: compare,
            lens: .friendship,
            friendUsername: "alice"
        )
        let love = HepanRhythmPresentation.make(
            compare: compare,
            lens: .love,
            friendUsername: "alice"
        )
        let career = HepanRhythmPresentation.make(
            compare: compare,
            lens: .career,
            friendUsername: "alice"
        )

        XCTAssertNotEqual(friend.headlineZh, love.headlineZh)
        XCTAssertNotEqual(love.headlineZh, career.headlineZh)
        // Dual meters stay the same — no pass/fail flip from lens.
        XCTAssertEqual(friend.meters.map(\.band), love.meters.map(\.band))
        XCTAssertEqual(friend.meters.map(\.score), career.meters.map(\.score))
        XCTAssertEqual(friend.overallScore, love.overallScore)
        for p in [friend, love, career] {
            XCTAssertFalse(HepanRhythmScoreMapper.containsBannedFragment(p.headlineZh))
            XCTAssertFalse(p.headlineZh.contains("不合婚"))
            XCTAssertFalse(p.headlineZh.contains("不宜往來"))
        }
    }

    // MARK: - AC: free 1-friend MVP shows full dual (no paywall teaser)

    func testFreeTierStillShowsFullDualPresentation() {
        let compare = sampleCompare(bazi: 30, ziwei: 25)
        let free = HepanRhythmPresentation.make(
            compare: compare,
            lens: .friendship,
            friendUsername: "free-user",
            isPremium: false
        )
        let premium = HepanRhythmPresentation.make(
            compare: compare,
            lens: .friendship,
            friendUsername: "free-user",
            isPremium: true
        )
        XCTAssertTrue(free.showsFullDual)
        XCTAssertTrue(premium.showsFullDual)
        XCTAssertEqual(free.meters.count, 2)
        XCTAssertEqual(free.meters.map(\.band), premium.meters.map(\.band))
        // Low scores still get weather labels — never hidden as “bad news”.
        XCTAssertEqual(free.meters[0].band, .practice)
        XCTAssertEqual(free.meters[1].band, .practice)
    }

    // MARK: - AC: analytics outside coreFunnel

    func testAnalyticsHepanScoreViewAndDetailExpand() {
        XCTAssertEqual(AnalyticsEvent.hepanScoreView.rawValue, "hepan_score_view")
        XCTAssertEqual(AnalyticsEvent.hepanScoreDetailExpand.rawValue, "hepan_score_detail_expand")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanScoreView))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanScoreDetailExpand))

        AnalyticsService.shared.trackHepanScoreView(lens: "友情", friendId: "f1")
        AnalyticsService.shared.trackHepanScoreDetailExpand(lens: "友情", friendId: "f1")
        XCTAssertEqual(memory.count(of: .hepanScoreView), 1)
        XCTAssertEqual(memory.count(of: .hepanScoreDetailExpand), 1)
        XCTAssertEqual(memory.events[0].properties["surface"], "hepan")
        XCTAssertEqual(memory.events[0].properties["lens"], "友情")
    }

    func testTraditionalChinesePrimaryEnglishSecondary() {
        XCTAssertEqual(HepanRhythmScoreCopyBank.sectionTitleZh, "相處節奏")
        XCTAssertEqual(HepanRhythmScoreCopyBank.baziTitleZh, "八字節奏")
        XCTAssertEqual(HepanRhythmScoreCopyBank.ziweiTitleZh, "紫微節奏")
        XCTAssertFalse(HepanRhythmScoreCopyBank.sectionTitleEn.isEmpty)
        XCTAssertFalse(HepanRhythmScoreCopyBank.detailControlEn.isEmpty)
    }
}
