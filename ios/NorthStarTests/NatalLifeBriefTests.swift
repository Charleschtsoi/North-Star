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
        XCTAssertFalse(a.schoolFrame.isEmpty)
        XCTAssertFalse(a.seasonNote.isEmpty)
        XCTAssertFalse(a.monthStemTenGod.isEmpty)
        XCTAssertFalse(a.monthOfficerNote.isEmpty)
        XCTAssertFalse(a.yearRootNote.isEmpty)
        XCTAssertFalse(a.hourAssistNote.isEmpty)
        XCTAssertEqual(a.areas.map(\.id), ["health", "career", "love", "family"])
        XCTAssertEqual(a.lifeWatchouts.count, 3)
        XCTAssertTrue(a.disclaimer.contains("子平") || a.schoolFrame.contains("子平"))
    }

    func testDifferentElementsProduceDifferentPacks() {
        let wood = fixture(year: "壬申", month: "丁未", day: "乙未", hour: "癸未", stem: "乙", element: "木")
        let fire = fixture(year: "甲子", month: "丙寅", day: "丙午", hour: "甲午", stem: "丙", element: "火")
        let woodBrief = NatalLifeBriefEngine.brief(for: wood)
        let fireBrief = NatalLifeBriefEngine.brief(for: fire)
        XCTAssertNotEqual(woodBrief.character, fireBrief.character)
        XCTAssertNotEqual(woodBrief.areas[0].body, fireBrief.areas[0].body)
        XCTAssertTrue(woodBrief.elementTitle.contains("木"))
        XCTAssertTrue(fireBrief.elementTitle.contains("火"))
    }

    func testSameDayMasterDifferentMonthSeasonDiffers() {
        // 乙木 in summer month 午 vs winter month 子
        let summer = fixture(year: "壬申", month: "丙午", day: "乙未", hour: "癸未", stem: "乙", element: "木")
        let winter = fixture(year: "壬申", month: "丙子", day: "乙未", hour: "癸未", stem: "乙", element: "木")
        let s = NatalLifeBriefEngine.brief(for: summer)
        let w = NatalLifeBriefEngine.brief(for: winter)
        XCTAssertNotEqual(s.seasonNote, w.seasonNote)
        XCTAssertTrue(s.monthOrderLabel.contains("夏"))
        XCTAssertTrue(w.monthOrderLabel.contains("冬"))
        // month stem both 丙 → same 十神 vs 乙
        XCTAssertEqual(s.monthStemTenGod, w.monthStemTenGod)
        XCTAssertEqual(s.monthStemTenGod, "食神")
    }

    func testMonthTenGodChangesWithMonthStem() {
        let shiShen = fixture(year: "壬申", month: "丁未", day: "乙未", hour: "癸未", stem: "乙", element: "木")
        let pianYin = fixture(year: "壬申", month: "癸未", day: "乙未", hour: "癸未", stem: "乙", element: "木")
        let a = NatalLifeBriefEngine.brief(for: shiShen)
        let b = NatalLifeBriefEngine.brief(for: pianYin)
        XCTAssertEqual(a.monthStemTenGod, "食神") // 乙 vs 丁
        XCTAssertEqual(b.monthStemTenGod, "偏印") // 乙 vs 癸（同陰）
        XCTAssertNotEqual(a.monthOfficerNote, b.monthOfficerNote)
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

    private func fixture(
        year: String,
        month: String,
        day: String,
        hour: String,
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
            identitySummary: element,
            approximatedTime: false,
            algorithm: "test"
        )
    }
}
