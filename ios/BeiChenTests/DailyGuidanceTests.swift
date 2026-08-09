import XCTest
@testable import BeiChen

final class DailyGuidanceTests: XCTestCase {
    func testGuidanceIsDeterministicForSameDayAndProfile() {
        let profile = LocalUserProfile(
            displayName: "Alex",
            gender: "male",
            birthYear: 1990,
            birthMonth: 5,
            birthDay: 15
        )
        let day = Calendar.current.date(from: DateComponents(year: 2026, month: 8, day: 9))!
        let a = DailyGuidanceLibrary.guidance(for: day, profile: profile)
        let b = DailyGuidanceLibrary.guidance(for: day, profile: profile)
        XCTAssertEqual(a, b)
        XCTAssertFalse(a.headline.isEmpty)
        XCTAssertEqual(a.categories.count, 4)
        XCTAssertTrue(a.invitation.contains("Alex"))
        XCTAssertFalse(a.doList.isEmpty)
        XCTAssertFalse(a.dontList.isEmpty)
    }

    func testCheckInIncrementsStreakAcrossDays() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: "beichen.daily.checkedDay")
        defaults.removeObject(forKey: "beichen.daily.streak")

        let day1 = Calendar.current.date(from: DateComponents(year: 2026, month: 8, day: 8))!
        let day2 = Calendar.current.date(from: DateComponents(year: 2026, month: 8, day: 9))!
        XCTAssertEqual(DailyCheckInStore.checkIn(on: day1), 1)
        XCTAssertEqual(DailyCheckInStore.checkIn(on: day2), 2)
        XCTAssertTrue(DailyCheckInStore.hasCheckedIn(on: day2))
    }
}
