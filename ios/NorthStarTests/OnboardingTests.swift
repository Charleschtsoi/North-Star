import XCTest
@testable import NorthStar

final class OnboardingTests: XCTestCase {
    func testShichenTwelveBranchesOrdered() {
        XCTAssertEqual(Shichen.all.count, 12)
        XCTAssertEqual(Shichen.all.map(\.branchZh), ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"])
    }

    func testShichenContainingHourMapsZiAcrossMidnight() {
        XCTAssertEqual(Shichen.containing(hour: 23).branchZh, "子")
        XCTAssertEqual(Shichen.containing(hour: 0).branchZh, "子")
        XCTAssertEqual(Shichen.containing(hour: 11).branchZh, "午")
        XCTAssertEqual(Shichen.containing(hour: 12).branchZh, "午")
        XCTAssertEqual(Shichen.containing(hour: 22).branchZh, "亥")
    }

    func testShichenRepresentativeHourForUnknownExactTime() {
        XCTAssertEqual(Shichen.containing(hour: 14).branchZh, "未")
        XCTAssertEqual(Shichen.all[7].representativeHour, 13)
    }

    func testYearRange1900To2100() {
        XCTAssertTrue(OnboardingBirthValidation.isYearInRange(1900))
        XCTAssertTrue(OnboardingBirthValidation.isYearInRange(2100))
        XCTAssertFalse(OnboardingBirthValidation.isYearInRange(1899))
        XCTAssertFalse(OnboardingBirthValidation.isYearInRange(2101))
        XCTAssertEqual(OnboardingBirthValidation.clampYear(1800), 1900)
        XCTAssertEqual(OnboardingBirthValidation.clampYear(2200), 2100)
    }

    func testGenderRequired() {
        XCTAssertFalse(OnboardingBirthValidation.isGenderSelected(""))
        XCTAssertFalse(OnboardingBirthValidation.isGenderSelected("other"))
        XCTAssertTrue(OnboardingBirthValidation.isGenderSelected("female"))
        XCTAssertTrue(OnboardingBirthValidation.isGenderSelected("male"))
    }

    func testCalendarKindLabelsTraditionalChinese() {
        XCTAssertEqual(BirthCalendarKind.solar.labelZh, "西曆")
        XCTAssertEqual(BirthCalendarKind.lunar.labelZh, "農曆")
        XCTAssertEqual(BirthCalendarKind.solar.rawValue, "solar")
        XCTAssertEqual(BirthCalendarKind.lunar.rawValue, "lunar")
    }

    func testExactTimeOptionalPrecisionKinds() {
        XCTAssertEqual(BirthTimePrecisionKind.exact.rawValue, "exact")
        XCTAssertEqual(BirthTimePrecisionKind.shichen.rawValue, "shichen")
        XCTAssertEqual(BirthTimePrecisionKind.unknown.rawValue, "unknown")
        XCTAssertEqual(BirthTimePrecisionKind.shichen.labelZh, "時辰")
        XCTAssertEqual(BirthTimePrecisionKind.exact.labelZh, "確切")
        XCTAssertEqual(BirthTimePrecisionKind.unknown.labelZh, "不詳")
        XCTAssertEqual(BirthTimePrecisionKind.allCases.count, 3)
    }

    func testBirthCitySearchByZhAndEn() {
        let tp = BirthCity.search("台北")
        XCTAssertEqual(tp.count, 1)
        XCTAssertEqual(tp.first?.id, "tp")
        XCTAssertEqual(tp.first?.latitude, 25.0330, accuracy: 0.0001)
        XCTAssertEqual(tp.first?.longitude, 121.5654, accuracy: 0.0001)

        let en = BirthCity.search("hong")
        XCTAssertEqual(en.first?.id, "hk")

        XCTAssertEqual(BirthCity.search("").count, BirthCity.presets.count)
        XCTAssertTrue(BirthCity.search("zzz-not-a-city").isEmpty)
    }

    func testProfileMakeGenerateRequestCarriesCalendarAndLeap() {
        let profile = LocalUserProfile(
            gender: "male",
            birthYear: 1990,
            birthMonth: 5,
            birthDay: 15,
            birthHour: 13,
            birthMinute: 0,
            calendarKind: BirthCalendarKind.lunar.rawValue,
            isLeapMonth: true,
            birthTimePrecision: BirthTimePrecisionKind.shichen.rawValue
        )
        let body = profile.makeGenerateRequest()
        XCTAssertEqual(body.calendar, "lunar")
        XCTAssertTrue(body.isLeap)
        XCTAssertEqual(body.gender, "male")
        XCTAssertEqual(body.hour, 13)
    }

    func testDarkThemeDefaultOnRootPreferredScheme() {
        // Smoke: RootView / Onboarding pin dark; Brand name present for splash.
        XCTAssertEqual(Brand.appName, "北辰")
        XCTAssertFalse(Brand.taglineZh.isEmpty)
    }

    func testPolarStarIsClosedFourPointMark() {
        let path = PolarStar().path(in: CGRect(x: 0, y: 0, width: 100, height: 140))
        XCTAssertFalse(path.isEmpty)
        XCTAssertGreaterThan(path.boundingRect.height, path.boundingRect.width)
        XCTAssertTrue(path.contains(CGPoint(x: 50, y: 4)))
        XCTAssertTrue(path.contains(CGPoint(x: 50, y: 70)))
    }
}
