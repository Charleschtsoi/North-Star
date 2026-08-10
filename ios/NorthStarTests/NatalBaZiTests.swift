import XCTest
@testable import NorthStar

final class NatalBaZiTests: XCTestCase {
    func testAlexHongKongPillarsMatchEngineGolden() {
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
        XCTAssertEqual(natal?.yearLabel, "壬申")
        XCTAssertEqual(natal?.monthLabel, "丁未")
        XCTAssertEqual(natal?.dayLabel, "乙未")
        XCTAssertEqual(natal?.hourLabel, "癸未")
        XCTAssertEqual(natal?.dayMasterStem, "乙")
        XCTAssertEqual(natal?.dayMasterElementZh, "木")
    }

    func testTaipeiMorningPillars() {
        let natal = NatalBaZiCaster.cast(
            year: 1988,
            month: 3,
            day: 15,
            hour: 8,
            minute: 30,
            latitude: 25.033,
            longitude: 121.5654,
            timezoneName: "Asia/Taipei",
            gender: "female"
        )
        XCTAssertEqual(natal?.yearLabel, "戊辰")
        XCTAssertEqual(natal?.monthLabel, "乙卯")
        XCTAssertEqual(natal?.dayLabel, "己巳")
        XCTAssertEqual(natal?.hourLabel, "戊辰")
    }

    func testDayPillarForKnownDates() {
        XCTAssertEqual(FourPillarsCalculator.dayGanZhi(year: 2026, month: 8, day: 9).label, "乙卯")
        XCTAssertEqual(FourPillarsCalculator.dayGanZhi(year: 1900, month: 1, day: 1).label, "甲戌")
        XCTAssertEqual(FourPillarsCalculator.dayGanZhi(year: 2000, month: 1, day: 1).label, "戊午")
    }

    func testTenGodPeerAndOutput() {
        // 乙 vs 乙 → 比肩; 乙 vs 丁 → 食神 (乙木生丁火, same yin)
        XCTAssertEqual(TenGods.name(dayMasterStem: "乙", otherStem: "乙"), "比肩")
        XCTAssertEqual(TenGods.name(dayMasterStem: "乙", otherStem: "丁"), "食神")
        XCTAssertEqual(TenGods.group(of: "食神"), "食傷")
    }

    func testPersistAndResolveNatal() {
        let profile = LocalUserProfile(
            displayName: "Alex",
            gender: "male",
            birthYear: 1992,
            birthMonth: 7,
            birthDay: 18,
            birthHour: 14,
            birthMinute: 5,
            latitude: 22.3193,
            longitude: 114.1694,
            timezoneName: "Asia/Hong_Kong"
        )
        let natal = NatalBaZiCaster.cast(from: profile)
        XCTAssertNotNil(natal)
        NatalBaZiCaster.persist(natal!, onto: profile)
        XCTAssertNotNil(profile.cachedNatalJSON)
        let resolved = NatalBaZiCaster.resolve(for: profile)
        XCTAssertEqual(resolved?.dayLabel, "乙未")
    }
}
