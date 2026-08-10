import XCTest
@testable import NorthStar

final class NatalLifeBriefTests: XCTestCase {
    func testWoodDayMasterBriefIsDeterministic() {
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
        let a = NatalLifeBriefEngine.brief(for: natal!)
        let b = NatalLifeBriefEngine.brief(for: natal!)
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.elementZh, "木")
        XCTAssertEqual(a.dayMasterLabelZh, "乙木")
        XCTAssertTrue(a.elementTitle.contains("木"))
        XCTAssertTrue(a.stemFlavor.contains("乙"))
        XCTAssertEqual(a.areas.map(\.id), ["health", "career", "love", "family"])
        XCTAssertEqual(a.lifeWatchouts.count, 3)
        XCTAssertTrue(a.disclaimer.contains("NorthStar"))
    }

    func testDifferentElementsProduceDifferentPacks() {
        let wood = NatalBaZi(
            yearLabel: "壬申",
            monthLabel: "丁未",
            dayLabel: "乙未",
            hourLabel: "癸未",
            dayMasterStem: "乙",
            dayMasterElementZh: "木",
            dayMasterLabelZh: "乙木",
            identitySummary: "木",
            approximatedTime: false,
            algorithm: "test"
        )
        let fire = NatalBaZi(
            yearLabel: "甲子",
            monthLabel: "丙寅",
            dayLabel: "丙午",
            hourLabel: "甲午",
            dayMasterStem: "丙",
            dayMasterElementZh: "火",
            dayMasterLabelZh: "丙火",
            identitySummary: "火",
            approximatedTime: false,
            algorithm: "test"
        )
        let woodBrief = NatalLifeBriefEngine.brief(for: wood)
        let fireBrief = NatalLifeBriefEngine.brief(for: fire)
        XCTAssertNotEqual(woodBrief.character, fireBrief.character)
        XCTAssertNotEqual(woodBrief.areas[0].body, fireBrief.areas[0].body)
        XCTAssertTrue(woodBrief.elementTitle.contains("木"))
        XCTAssertTrue(fireBrief.elementTitle.contains("火"))
    }

    func testBriefFromProfileMatchesCast() {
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
        let fromProfile = NatalLifeBriefEngine.brief(for: profile)
        let natal = NatalBaZiCaster.cast(from: profile)
        XCTAssertNotNil(fromProfile)
        XCTAssertNotNil(natal)
        XCTAssertEqual(fromProfile, NatalLifeBriefEngine.brief(for: natal!))
    }
}
