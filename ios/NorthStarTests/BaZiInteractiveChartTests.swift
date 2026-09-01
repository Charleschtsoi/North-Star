import XCTest
@testable import NorthStar

/// NS-28 — interactive 八字 chart acceptance coverage.
final class BaZiInteractiveChartTests: XCTestCase {

    private func sampleNatal() -> NatalBaZi {
        NatalBaZi(
            yearLabel: "壬申",
            monthLabel: "丁未",
            dayLabel: "乙未",
            hourLabel: "癸未",
            dayMasterStem: "乙",
            dayMasterElementZh: "木",
            dayMasterLabelZh: "乙木",
            identitySummary: "乙木 · 命宮",
            approximatedTime: false,
            algorithm: "test"
        )
    }

    // MARK: - 四柱 display with color-coded 五行

    func testWuXingColorsMapStemAndBranchElements() {
        XCTAssertEqual(WuXingColors.elementZh(ofStem: "甲"), "木")
        XCTAssertEqual(WuXingColors.elementZh(ofStem: "丙"), "火")
        XCTAssertEqual(WuXingColors.elementZh(ofStem: "戊"), "土")
        XCTAssertEqual(WuXingColors.elementZh(ofStem: "庚"), "金")
        XCTAssertEqual(WuXingColors.elementZh(ofStem: "壬"), "水")
        XCTAssertEqual(WuXingColors.elementZh(ofBranch: "子"), "水")
        XCTAssertEqual(WuXingColors.elementZh(ofBranch: "卯"), "木")
        XCTAssertEqual(WuXingColors.elementZh(ofBranch: "午"), "火")
        XCTAssertEqual(WuXingColors.elementZh(ofBranch: "酉"), "金")
        XCTAssertEqual(WuXingColors.elementZh(ofBranch: "辰"), "土")
        // Colors are distinct across the five elements.
        let colors = Set(WuXingColors.orderZh.map { String(describing: WuXingColors.color(forElementZh: $0)) })
        XCTAssertEqual(colors.count, 5)
    }

    func testFourPillarsLabelsPreservedOnNatal() {
        let natal = sampleNatal()
        XCTAssertEqual(natal.yearLabel, "壬申")
        XCTAssertEqual(natal.monthLabel, "丁未")
        XCTAssertEqual(natal.dayLabel, "乙未")
        XCTAssertEqual(natal.hourLabel, "癸未")
    }

    // MARK: - 十神 overlay toggle (engine contract)

    func testTenGodsRelativeToDayMaster() {
        let natal = sampleNatal()
        // 日主 乙; 年干 壬 → 正印 (water produces wood, opposite polarity)
        XCTAssertEqual(TenGods.name(dayMasterStem: natal.dayMasterStem, otherStem: natal.yearStem), "正印")
        // 月干 丁 → 食神 (wood produces fire, same yin)
        XCTAssertEqual(TenGods.name(dayMasterStem: natal.dayMasterStem, otherStem: natal.monthStem), "食神")
        // 時干 癸 → 偏印
        XCTAssertEqual(TenGods.name(dayMasterStem: natal.dayMasterStem, otherStem: natal.hourStem), "偏印")
    }

    // MARK: - Horizontal 大運 timeline

    func testDayunForwardForYangMale() {
        // 壬 = yang water; male → 順行
        let natal = sampleNatal()
        let tl = DayunEngine.timeline(
            natal: natal,
            gender: "male",
            birthYear: 1992,
            birthMonth: 7,
            birthDay: 18,
            birthHour: 14,
            birthMinute: 5
        )
        XCTAssertTrue(tl.forward)
        XCTAssertEqual(tl.directionZh, "順行")
        XCTAssertEqual(tl.decades.count, 8)
        // First decade = next after month 丁未
        XCTAssertEqual(tl.decades[0].labelZh, DayunEngine.stepSexagenary(
            DayunEngine.ganZhi(fromLabel: natal.monthLabel)!,
            by: 1
        ).label)
        XCTAssertLessThan(tl.decades[0].startAge, tl.decades[0].endAge)
        XCTAssertEqual(tl.decades[1].startAge, tl.decades[0].startAge + 10)
    }

    func testDayunReverseForYangFemale() {
        let natal = sampleNatal()
        let tl = DayunEngine.timeline(
            natal: natal,
            gender: "female",
            birthYear: 1992,
            birthMonth: 7,
            birthDay: 18
        )
        XCTAssertFalse(tl.forward)
        XCTAssertEqual(tl.directionZh, "逆行")
        XCTAssertEqual(tl.decades[0].labelZh, DayunEngine.stepSexagenary(
            DayunEngine.ganZhi(fromLabel: natal.monthLabel)!,
            by: -1
        ).label)
    }

    func testDayunDecadesAreTappableIdentifiers() {
        let natal = sampleNatal()
        let tl = DayunEngine.timeline(
            natal: natal,
            gender: "male",
            birthYear: 1990,
            birthMonth: 1,
            birthDay: 1
        )
        let ids = tl.decades.map(\.id)
        XCTAssertEqual(ids, Array(0..<tl.decades.count))
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    // MARK: - 流年 / 流月 drill-down

    func testLiunianTenYearsPerDecade() {
        let natal = sampleNatal()
        let tl = DayunEngine.timeline(
            natal: natal,
            gender: "male",
            birthYear: 1992,
            birthMonth: 7,
            birthDay: 18
        )
        let decade = tl.decades[0]
        let years = DayunEngine.annuals(for: decade)
        XCTAssertEqual(years.count, 10)
        XCTAssertEqual(years.first?.year, decade.startYear)
        XCTAssertEqual(years.last?.year, decade.startYear + 9)
        // 1992 → 壬申 ((1992-4)%60)
        let y1992 = DayunEngine.annuals(for: DayunEngine.Decade(
            index: 0, pillar: GanZhi(stemIndex: 0, branchIndex: 0),
            startAge: 0, endAge: 9, startYear: 1992
        )).first
        XCTAssertEqual(y1992?.labelZh, "壬申")
    }

    func testLiuyueTwelveMonthsFromWuhuDun() {
        let annual = DayunEngine.Annual(year: 2024, pillar: GanZhi.fromSexagenaryIndex((2024 - 4) % 60))
        let months = DayunEngine.monthlies(for: annual)
        XCTAssertEqual(months.count, 12)
        XCTAssertEqual(months[0].branchZh, "寅")
        XCTAssertEqual(months[11].branchZh, "丑")
        // 甲年 → 丙寅起月 (五虎遁)
        // 2024 is 甲辰
        XCTAssertEqual(annual.pillar.stem, "甲")
        XCTAssertEqual(months[0].labelZh, "丙寅")
    }

    // MARK: - 神煞 tap → explanation (reframe, not scare)

    func testShenShaHitsUseAllowlistAndReframeGlossary() {
        let natal = sampleNatal()
        let hits = ShenShaEngine.annotate(natal: natal)
        for hit in hits {
            XCTAssertFalse(ShenShaDenylist.isDenied(hit.kind.rawValue))
            let entry = ShenShaGlossary.entry(for: hit.kind)
            XCTAssertFalse(entry.tendency.isEmpty)
            XCTAssertFalse(entry.practice.isEmpty)
            let scare = ["血光", "守寡", "克死", "亡故", "孤獨終老"]
            for word in scare {
                XCTAssertFalse(entry.tendency.contains(word), "Fear copy leaked: \(word)")
                XCTAssertFalse(entry.practice.contains(word), "Fear copy leaked: \(word)")
            }
        }
        XCTAssertFalse(ShenShaGlossary.policyDisclaimer.isEmpty)
    }

    // MARK: - 五行 radar + 格局/喜用神 summary

    func testFiveElementRatiosFeedRadarOrder() {
        let natal = sampleNatal()
        let snap = ChartPatternEngine.snapshot(for: natal)
        let ratios = snap.strength.fiveElements.ratios
        for el in WuXingColors.orderZh {
            XCTAssertNotNil(ratios[el])
            XCTAssertGreaterThanOrEqual(ratios[el] ?? -1, 0)
        }
        let sum = WuXingColors.orderZh.reduce(0.0) { $0 + (ratios[$1] ?? 0) }
        XCTAssertEqual(sum, 1.0, accuracy: 0.02)
    }

    func testGeJuAndYongShenSummaryPresent() {
        let natal = sampleNatal()
        let snap = ChartPatternEngine.snapshot(for: natal)
        XCTAssertFalse(snap.geJu.nameZh.isEmpty)
        XCTAssertTrue(snap.geJu.nameZh.contains("格"))
        XCTAssertFalse(snap.yongShen.usefulGroups.isEmpty)
        XCTAssertFalse(snap.yongShen.usefulElements.isEmpty)
        XCTAssertFalse(snap.yongShen.summary.isEmpty)
        XCTAssertFalse(snap.strength.labelZh.isEmpty)
    }

    func testQiYunAgeIsBounded() {
        let age = DayunEngine.qiYunAgeYears(
            forward: true,
            year: 1992,
            month: 7,
            day: 18,
            hour: 14,
            minute: 5
        )
        XCTAssertGreaterThan(age, 0)
        XCTAssertLessThanOrEqual(age, 12)
    }
}
