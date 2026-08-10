import XCTest
@testable import NorthStar

final class DailyGuidanceTests: XCTestCase {
    func testGuidanceIsDeterministicForSameDayAndProfile() {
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
        let day = Calendar.current.date(from: DateComponents(year: 2026, month: 8, day: 9))!
        let a = DailyGuidanceLibrary.guidance(for: day, profile: profile)
        let b = DailyGuidanceLibrary.guidance(for: day, profile: profile)
        XCTAssertEqual(a, b)
        XCTAssertFalse(a.headline.isEmpty)
        XCTAssertEqual(a.categories.count, 4)
        XCTAssertEqual(a.dayMasterLabelZh, "乙木")
        XCTAssertEqual(a.dayPillarLabel, "乙卯")
        XCTAssertNotNil(a.tenGodZh)
        XCTAssertFalse(a.doList.isEmpty)
        XCTAssertFalse(a.dontList.isEmpty)
    }

    func testDifferentDayMastersProduceDifferentGuidanceOnSameDay() {
        let day = Calendar.current.date(from: DateComponents(year: 2026, month: 8, day: 9))!
        let wood = LocalUserProfile(
            displayName: "A",
            gender: "female",
            birthYear: 1992,
            birthMonth: 7,
            birthDay: 18,
            birthHour: 14,
            birthMinute: 5,
            latitude: 22.3193,
            longitude: 114.1694,
            timezoneName: "Asia/Hong_Kong"
        )
        let metal = LocalUserProfile(
            displayName: "B",
            gender: "female",
            birthYear: 1975,
            birthMonth: 11,
            birthDay: 20,
            birthHour: 19,
            birthMinute: 45,
            latitude: 31.2304,
            longitude: 121.4737,
            timezoneName: "Asia/Shanghai"
        )
        let g1 = DailyGuidanceLibrary.guidance(for: day, profile: wood)
        let g2 = DailyGuidanceLibrary.guidance(for: day, profile: metal)
        XCTAssertNotEqual(g1.dayMasterLabelZh, g2.dayMasterLabelZh)
        XCTAssertNotEqual(g1.body, g2.body)
    }

    func testNotificationBodyIncludesDayMaster() {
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
        let day = Calendar.current.date(from: DateComponents(year: 2026, month: 8, day: 9))!
        let body = DailyGuidanceLibrary.notificationBody(for: day, profile: profile)
        XCTAssertTrue(body.contains("乙木"))
    }

    func testCheckInIncrementsStreakAcrossDays() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: "northstar.daily.checkedDay")
        defaults.removeObject(forKey: "northstar.daily.streak")

        let day1 = Calendar.current.date(from: DateComponents(year: 2026, month: 8, day: 8))!
        let day2 = Calendar.current.date(from: DateComponents(year: 2026, month: 8, day: 9))!
        XCTAssertEqual(DailyCheckInStore.checkIn(on: day1), 1)
        XCTAssertEqual(DailyCheckInStore.checkIn(on: day2), 2)
        XCTAssertTrue(DailyCheckInStore.hasCheckedIn(on: day2))
    }
}
