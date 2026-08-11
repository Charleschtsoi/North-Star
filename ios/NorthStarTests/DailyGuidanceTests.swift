import XCTest
@testable import NorthStar

final class DailyGuidanceTests: XCTestCase {
    private let suiteName = "northstar.tests.dailyGuidance.\(UUID().uuidString)"
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
        NotificationCopyStore.reset(defaults: defaults)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    func testGuidanceIsDeterministicForSameDayAndProfile() {
        let profile = sampleWoodProfile()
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
        let wood = sampleWoodProfile()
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

    func testNotificationBodyIncludesDayMasterAndTransit() {
        let profile = sampleWoodProfile()
        let day = Calendar.current.date(from: DateComponents(year: 2026, month: 8, day: 9))!
        let body = DailyGuidanceLibrary.notificationBody(
            for: day,
            profile: profile,
            defaults: defaults
        )
        XCTAssertTrue(body.contains("乙木"), body)
        XCTAssertTrue(body.contains("流日"), body)
        XCTAssertTrue(body.contains("乙卯"), body)
    }

    func testNotificationBodiesAvoidDuplicatesAcross30Days() {
        let profile = sampleWoodProfile()
        var seenBodies = Set<String>()
        var seenLines = Set<String>()
        let start = Calendar.current.date(from: DateComponents(year: 2026, month: 8, day: 1))!

        for offset in 0..<30 {
            let day = Calendar.current.date(byAdding: .day, value: offset, to: start)!
            let body = DailyGuidanceLibrary.notificationBody(
                for: day,
                profile: profile,
                record: true,
                defaults: defaults
            )
            let lineKey = body.split(separator: " · ").last.map(String.init) ?? body
            XCTAssertFalse(
                seenBodies.contains(body),
                "Duplicate full push on day +\(offset): \(body)"
            )
            XCTAssertFalse(
                seenLines.contains(lineKey),
                "Duplicate practice line on day +\(offset): \(lineKey)"
            )
            seenBodies.insert(body)
            seenLines.insert(lineKey)
        }
        XCTAssertEqual(seenBodies.count, 30)
        XCTAssertEqual(seenLines.count, 30)
    }

    func testNotificationBodyStableWhenAlreadyRecordedForDay() {
        let profile = sampleWoodProfile()
        let day = Calendar.current.date(from: DateComponents(year: 2026, month: 8, day: 9))!
        let first = DailyGuidanceLibrary.notificationBody(
            for: day,
            profile: profile,
            record: true,
            defaults: defaults
        )
        let second = DailyGuidanceLibrary.notificationBody(
            for: day,
            profile: profile,
            record: true,
            defaults: defaults
        )
        XCTAssertEqual(first, second)
    }

    func testBrandAppNameIsBeiChenZh() {
        XCTAssertEqual(Brand.appName, "北辰")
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

    private func sampleWoodProfile() -> LocalUserProfile {
        LocalUserProfile(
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
    }
}
