import XCTest
@testable import NorthStar

final class ShenShaTests: XCTestCase {
    func testAlexChartHasAllowlistedHitsOnly() {
        let natal = NatalBaZiCaster.cast(
            year: 1992,
            month: 7,
            day: 18,
            hour: 14,
            minute: 5,
            latitude: 22.3193,
            longitude: 114.1694,
            timezoneName: "Asia/Hong_Kong",
            gender: "male",
            displayName: "Alex"
        )
        XCTAssertNotNil(natal)
        let hits = ShenShaEngine.annotate(natal: natal!)
        XCTAssertLessThanOrEqual(hits.count, ShenShaEngine.consumerCap)
        for hit in hits {
            XCTAssertFalse(ShenShaDenylist.isDenied(hit.kind.rawValue))
            let entry = ShenShaGlossary.entry(for: hit.kind)
            XCTAssertFalse(entry.tendency.isEmpty)
            XCTAssertFalse(entry.practice.isEmpty)
            XCTAssertFalse(entry.tendency.contains("血光"))
            XCTAssertFalse(entry.tendency.contains("守寡"))
            XCTAssertFalse(entry.tendency.contains("孤獨終老"))
        }
    }

    func testDenylistFiltersScareNames() {
        let input = ["天乙貴人", "喪門", "血刃", "華蓋", "披麻", "孤辰"]
        XCTAssertEqual(
            ShenShaDenylist.filterConsumerVisible(input),
            ["天乙貴人", "華蓋"]
        )
    }

    func testKuiGangDayPillar() {
        let natal = NatalBaZi(
            yearLabel: "甲子",
            monthLabel: "丙寅",
            dayLabel: "庚辰",
            hourLabel: "戊寅",
            dayMasterStem: "庚",
            dayMasterElementZh: "金",
            dayMasterLabelZh: "庚金",
            identitySummary: "test",
            approximatedTime: false,
            algorithm: "test"
        )
        let hits = ShenShaEngine.annotate(natal: natal)
        XCTAssertTrue(hits.contains(where: { $0.kind == .kuiGang }))
        let entry = ShenShaGlossary.entry(for: .kuiGang)
        XCTAssertTrue(entry.tendency.contains("果決") || entry.practice.contains("柔軟"))
        XCTAssertFalse(entry.tendency.contains("克夫"))
    }

    func testYangRenForJia() {
        let natal = NatalBaZi(
            yearLabel: "甲子",
            monthLabel: "丁卯",
            dayLabel: "甲子",
            hourLabel: "甲子",
            dayMasterStem: "甲",
            dayMasterElementZh: "木",
            dayMasterLabelZh: "甲木",
            identitySummary: "test",
            approximatedTime: false,
            algorithm: "test"
        )
        let hits = ShenShaEngine.annotate(natal: natal)
        XCTAssertTrue(hits.contains(where: { $0.kind == .yangRen && $0.anchor == "卯" }))
        let entry = ShenShaGlossary.entry(for: .yangRen)
        XCTAssertTrue(entry.tendency.contains("行動力") || entry.tendency.contains("能量"))
        XCTAssertFalse(entry.tendency.contains("血光"))
    }

    func testTianYiForJiaSeesChou() {
        let natal = NatalBaZi(
            yearLabel: "乙丑",
            monthLabel: "戊寅",
            dayLabel: "甲子",
            hourLabel: "甲子",
            dayMasterStem: "甲",
            dayMasterElementZh: "木",
            dayMasterLabelZh: "甲木",
            identitySummary: "test",
            approximatedTime: false,
            algorithm: "test"
        )
        let hits = ShenShaEngine.annotate(natal: natal)
        XCTAssertTrue(hits.contains(where: { $0.kind == .tianYi }))
    }

    func testGlossaryCoversEntireAllowlist() {
        for kind in ShenShaKind.allCases {
            let e = ShenShaGlossary.entry(for: kind)
            XCTAssertEqual(e.kind, kind)
            XCTAssertFalse(e.tendency.isEmpty)
            XCTAssertFalse(e.practice.isEmpty)
        }
    }

    func testConsumerCapDedupesKinds() {
        let natal = NatalBaZi(
            yearLabel: "甲寅",
            monthLabel: "丙寅",
            dayLabel: "甲寅",
            hourLabel: "甲寅",
            dayMasterStem: "甲",
            dayMasterElementZh: "木",
            dayMasterLabelZh: "甲木",
            identitySummary: "test",
            approximatedTime: false,
            algorithm: "test"
        )
        let hits = ShenShaEngine.annotate(natal: natal)
        let kinds = hits.map(\.kind)
        XCTAssertEqual(kinds.count, Set(kinds).count)
        XCTAssertLessThanOrEqual(hits.count, ShenShaEngine.consumerCap)
    }
}
