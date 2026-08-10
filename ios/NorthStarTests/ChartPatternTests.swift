import XCTest
@testable import NorthStar

final class ChartPatternTests: XCTestCase {
    func testSeasonPhasesMatchBackend() {
        XCTAssertEqual(DayMasterStrengthEngine.seasonPhase(monthBranch: "午", elementZh: "火"), "旺")
        XCTAssertEqual(DayMasterStrengthEngine.seasonPhase(monthBranch: "午", elementZh: "木"), "休")
        XCTAssertEqual(DayMasterStrengthEngine.seasonPhase(monthBranch: "子", elementZh: "水"), "旺")
        XCTAssertEqual(DayMasterStrengthEngine.seasonPhase(monthBranch: "子", elementZh: "火"), "死")
        XCTAssertEqual(DayMasterStrengthEngine.seasonPhase(monthBranch: "辰", elementZh: "土"), "旺")
    }

    func testClassifyThresholds() {
        XCTAssertEqual(DayMasterStrengthEngine.classify(total: 4.5).labelZh, "身強")
        XCTAssertEqual(DayMasterStrengthEngine.classify(total: 2.0).labelZh, "偏強")
        XCTAssertEqual(DayMasterStrengthEngine.classify(total: 0.0).labelZh, "中和")
        XCTAssertEqual(DayMasterStrengthEngine.classify(total: -1.9).labelZh, "偏弱")
        XCTAssertEqual(DayMasterStrengthEngine.classify(total: -2.0).labelZh, "身弱")
    }

    func testStrongJiaInSpring() {
        let natal = fixture("甲寅", "丙寅", "甲寅", "乙卯", stem: "甲", element: "木")
        let s = DayMasterStrengthEngine.analyze(natal: natal)
        XCTAssertEqual(s.seasonPhaseZh, "旺")
        XCTAssertEqual(s.deLing, 3.0)
        XCTAssertGreaterThanOrEqual(s.total, 4.5)
        XCTAssertEqual(s.labelZh, "身強")
        let y = YongShenEngine.advice(for: s)
        XCTAssertTrue(y.usefulGroups.contains("食傷") || y.usefulGroups.contains("官殺"))
        XCTAssertFalse(y.summary.contains("血光"))
    }

    func testWeakBingInWinter() {
        let natal = fixture("壬子", "庚子", "丙子", "壬子", stem: "丙", element: "火")
        let s = DayMasterStrengthEngine.analyze(natal: natal)
        XCTAssertEqual(s.seasonPhaseZh, "死")
        XCTAssertEqual(s.deLing, -2.0)
        XCTAssertEqual(s.deDi, 0.0, accuracy: 0.001)
        XCTAssertEqual(s.deShi, 0.0, accuracy: 0.001)
        XCTAssertLessThanOrEqual(s.total, -2.0)
        XCTAssertEqual(s.labelZh, "身弱")
        let y = YongShenEngine.advice(for: s)
        XCTAssertTrue(y.usefulGroups.contains("印綬"))
        XCTAssertTrue(y.usefulElements.contains("木") || y.usefulElements.contains("火"))
    }

    func testAlexPillarsStrengthParity() {
        // 壬申 丁未 乙未 癸未 — backend total ≈ 2.7 → 偏強, 木囚於未
        let natal = fixture("壬申", "丁未", "乙未", "癸未", stem: "乙", element: "木")
        let s = DayMasterStrengthEngine.analyze(natal: natal)
        XCTAssertEqual(s.seasonPhaseZh, "囚")
        XCTAssertEqual(s.deLing, -1.0)
        XCTAssertEqual(s.total, 2.7, accuracy: 0.05)
        XCTAssertEqual(s.labelZh, "偏強")
        let ratios = s.fiveElements.ratios
        XCTAssertEqual(ratios.values.reduce(0, +), 1.0, accuracy: 1e-9)
    }

    func testGeJuFromMonthMainQi() {
        // 未本氣己；乙 vs 己 = 偏財 → 偏財格
        let natal = fixture("壬申", "丁未", "乙未", "癸未", stem: "乙", element: "木")
        let g = GeJuEngine.classify(natal: natal)
        XCTAssertEqual(g.monthMainQiStem, "己")
        XCTAssertEqual(g.tenGodZh, "偏財")
        XCTAssertEqual(g.nameZh, "偏財格")
        XCTAssertFalse(g.summary.contains("注定"))
    }

    func testJianLuPattern() {
        let natal = fixture("甲子", "甲寅", "甲子", "甲子", stem: "甲", element: "木")
        let g = GeJuEngine.classify(natal: natal)
        XCTAssertEqual(g.nameZh, "建祿格")
    }

    func testZhengGuanPattern() {
        // 酉本氣辛；甲 vs 辛 = 正官
        let natal = fixture("甲子", "辛酉", "甲子", "甲子", stem: "甲", element: "木")
        let g = GeJuEngine.classify(natal: natal)
        XCTAssertEqual(g.nameZh, "正官格")
        XCTAssertEqual(g.tenGodZh, "正官")
    }

    func testSnapshotBundlesAll() {
        let natal = fixture("壬申", "丁未", "乙未", "癸未", stem: "乙", element: "木")
        let snap = ChartPatternEngine.snapshot(for: natal)
        XCTAssertEqual(snap.strength.labelZh, "偏強")
        XCTAssertEqual(snap.geJu.nameZh, "偏財格")
        XCTAssertFalse(snap.yongShen.usefulGroups.isEmpty)
        XCTAssertFalse(snap.yongShen.glossaryKey.isEmpty)
        XCTAssertFalse(snap.geJu.glossaryKey.isEmpty)
    }

    private func fixture(
        _ year: String,
        _ month: String,
        _ day: String,
        _ hour: String,
        stem: String,
        element: String
    ) -> NatalBaZi {
        NatalBaZi(
            yearLabel: year,
            monthLabel: month,
            dayLabel: day,
            hourLabel: hour,
            dayMasterStem: stem,
            dayMasterElementZh: element,
            dayMasterLabelZh: "\(stem)\(element)",
            identitySummary: "test",
            approximatedTime: false,
            algorithm: "test"
        )
    }
}
