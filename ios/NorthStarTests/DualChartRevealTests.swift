import XCTest
@testable import NorthStar

/// NS-24 — Onboarding dual chart reveal animation.
final class DualChartRevealTests: XCTestCase {

    // MARK: - Content snapshot (八字 pillars + 五行 + 命宮主星)

    func testContentFromDualChartMapsPillarsWuXingAndMingGong() throws {
        let chart = try Self.sampleDualChart()
        let content = DualChartRevealContent.from(chart: chart, natal: nil)
        XCTAssertNotNil(content)
        XCTAssertEqual(content?.pillars.map(\.title), ["年", "月", "日", "時"])
        XCTAssertEqual(content?.pillars.map(\.label), ["庚午", "辛巳", "庚辰", "甲申"])
        XCTAssertEqual(content?.dayMaster, "庚金")
        XCTAssertEqual(content?.mingGongStars, ["紫微", "天府"])
        XCTAssertTrue(content?.identitySummary.contains("庚金") == true)
        XCTAssertTrue(content?.identitySummary.contains("紫微") == true)
        XCTAssertEqual(content?.fiveElementRatios["金"], 0.4, accuracy: 0.0001)
        XCTAssertTrue(content?.hasZiWei == true)
        XCTAssertEqual(content?.palaces.count, 12)
        XCTAssertEqual(content?.wuxingJuZh, "土五局")
    }

    func testContentFromNatalOfflineUsesPlaceholderMingGong() {
        let natal = NatalBaZi(
            yearLabel: "甲子",
            monthLabel: "乙丑",
            dayLabel: "丙寅",
            hourLabel: "丁卯",
            dayMasterStem: "丙",
            dayMasterElementZh: "火",
            dayMasterLabelZh: "丙火",
            identitySummary: "丙火 · 命宮",
            approximatedTime: false,
            algorithm: "test"
        )
        let content = DualChartRevealContent.from(chart: nil, natal: natal)
        XCTAssertEqual(content?.pillars.count, 4)
        XCTAssertEqual(content?.dayMaster, "丙火")
        XCTAssertTrue(content?.mingGongStars.isEmpty == true)
        XCTAssertEqual(content?.identitySummary, "丙火 · 命宮")
        XCTAssertFalse(content?.hasZiWei == true)
        XCTAssertFalse(content?.fiveElementRatios.isEmpty == true)
    }

    // MARK: - 紫微 radial build order

    func testRadialBuildStartsAtLifePalaceClockwise() throws {
        let chart = try Self.sampleDualChart()
        let ordered = DualChartRevealTiming.radialBuildOrder(palaces: chart.ziwei.palaces)
        XCTAssertEqual(ordered.count, 12)
        XCTAssertTrue(ordered.first?.isLife == true)
        XCTAssertEqual(ordered.first?.name, "命宮")
        // Clockwise on 地支: successive resolvedBranchIndex differ by +1 mod 12.
        for i in 0..<(ordered.count - 1) {
            let a = ordered[i].resolvedBranchIndex
            let b = ordered[i + 1].resolvedBranchIndex
            XCTAssertEqual((a + 1) % 12, b, "radial step \(i): \(a) → \(b)")
        }
    }

    // MARK: - Phase machine: card-flip → build → summary

    func testAdvanceFlipsFourPillarsThenBuildsTwelvePalaces() {
        var phase: DualChartRevealPhase = .baziFlip(visibleCount: 0)
        for expected in 1...4 {
            phase = DualChartRevealTiming.advance(from: phase, hasZiWei: true, reduceMotion: false)
            XCTAssertEqual(phase, .baziFlip(visibleCount: expected))
        }
        phase = DualChartRevealTiming.advance(from: phase, hasZiWei: true, reduceMotion: false)
        XCTAssertEqual(phase, .ziweiBuild(visibleCount: 0))
        for expected in 1...12 {
            phase = DualChartRevealTiming.advance(from: phase, hasZiWei: true, reduceMotion: false)
            if expected < 12 {
                XCTAssertEqual(phase, .ziweiBuild(visibleCount: expected))
            } else {
                XCTAssertEqual(phase, .ziweiBuild(visibleCount: 12))
            }
        }
        phase = DualChartRevealTiming.advance(from: phase, hasZiWei: true, reduceMotion: false)
        XCTAssertEqual(phase, .summary)
    }

    func testAdvanceWithoutZiWeiSkipsPalaceBuild() {
        var phase: DualChartRevealPhase = .baziFlip(visibleCount: 4)
        phase = DualChartRevealTiming.advance(from: phase, hasZiWei: false, reduceMotion: false)
        XCTAssertEqual(phase, .summary)
    }

    // MARK: - Reduced motion

    func testReduceMotionJumpsToSummary() {
        let fromLoading = DualChartRevealTiming.advance(
            from: .loading, hasZiWei: true, reduceMotion: true
        )
        XCTAssertEqual(fromLoading, .summary)

        let fromFlip = DualChartRevealTiming.advance(
            from: .baziFlip(visibleCount: 1), hasZiWei: true, reduceMotion: true
        )
        XCTAssertEqual(fromFlip, .summary)
        XCTAssertNil(
            DualChartRevealTiming.nextDelay(
                for: .baziFlip(visibleCount: 0),
                hasZiWei: true,
                reduceMotion: true
            )
        )
    }

    // MARK: - Loading / error phases

    @MainActor
    func testControllerLoadingAndErrorStates() {
        let controller = DualChartRevealController()
        XCTAssertEqual(controller.phase, .idle)
        controller.beginLoading()
        XCTAssertEqual(controller.phase, .loading)
        controller.fail("網路錯誤")
        if case .error(let message) = controller.phase {
            XCTAssertEqual(message, "網路錯誤")
        } else {
            XCTFail("expected error phase")
        }
        controller.retryLoading()
        XCTAssertEqual(controller.phase, .loading)
    }

    @MainActor
    func testControllerPresentWithReduceMotionLandsOnSummary() throws {
        let chart = try Self.sampleDualChart()
        let content = DualChartRevealContent.from(chart: chart, natal: nil)!
        let controller = DualChartRevealController()
        controller.reduceMotion = true
        controller.present(content: content)
        XCTAssertEqual(controller.phase, .summary)
        XCTAssertEqual(controller.content?.mingGongStars, ["紫微", "天府"])
    }

    // MARK: - Timing constants use pillarFlip motion

    func testStaggerUsesInkMotionPillarFlipDuration() {
        XCTAssertGreaterThan(InkMotion.pillarFlipDuration, 0)
        XCTAssertGreaterThan(DualChartRevealTiming.pillarStagger, 0)
        XCTAssertGreaterThan(DualChartRevealTiming.palaceStagger, 0)
        XCTAssertEqual(DualChartRevealTiming.pillarCount, 4)
        XCTAssertEqual(DualChartRevealTiming.palaceCount, 12)
    }

    // MARK: Fixtures

    private static func sampleDualChart() throws -> DualChartResponse {
        let palaces: [[String: Any]] = (0..<12).map { i in
            let names = [
                "命宮", "兄弟", "夫妻", "子女", "財帛", "疾厄",
                "遷移", "交友", "事業", "田宅", "福德", "父母",
            ]
            let branches = ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]
            return [
                "index": i,
                "name": names[i],
                "branch": branches[i],
                "branch_index": i,
                "is_life": i == 0,
                "is_body": i == 6,
                "stars": i == 0
                    ? [["name_zh": "紫微", "class": "major"], ["name_zh": "天府", "class": "major"]]
                    : [["name_zh": "天機", "class": "major"]],
            ]
        }
        let object: [String: Any] = [
            "version": 1,
            "schema": "dual_chart",
            "identity": [
                "day_master": "庚金",
                "ming_gong_stars": ["紫微", "天府"],
                "summary": "庚金 · 紫微天府",
                "gender_zh": "女",
                "wuxing_ju": "土五局",
            ],
            "bazi": [
                "labels": ["year": "庚午", "month": "辛巳", "day": "庚辰", "hour": "甲申"],
                "day_master": ["stem": "庚", "element_zh": "金", "label_zh": "庚金"],
                "element_strength": [
                    "five_elements": [
                        "ratios_zh": ["金": 0.4, "木": 0.15, "水": 0.15, "火": 0.15, "土": 0.15],
                    ],
                    "day_master_strength": ["label_zh": "偏強"],
                ],
            ],
            "ziwei": [
                "ming_gong_stars": ["紫微", "天府"],
                "palaces": palaces,
                "wuxing_ju": ["name_zh": "土五局", "number": 5],
            ],
        ]
        let data = try JSONSerialization.data(withJSONObject: object)
        return try JSONDecoder().decode(DualChartResponse.self, from: data)
    }
}
