import XCTest
@testable import NorthStar

/// NS-151 — 「為何要選曆法」 why-first + 閏月 / 立春 honesty.
final class OnboardingCalendarWhyTests: XCTestCase {
    func testStepIndexIsDateStep() {
        XCTAssertEqual(OnboardingCalendarWhy.onboardingStepIndex, 2)
        XCTAssertEqual(
            OnboardingCalendarWhy.onboardingStepIndex,
            OnboardingGenderWhy.birthDateStepIndex
        )
        XCTAssertLessThan(
            OnboardingCalendarWhy.onboardingStepIndex,
            OnboardingGenderWhy.onboardingStepIndex
        )
    }

    func testWhyFirstCopyIsCalm() {
        XCTAssertEqual(OnboardingCalendarWhy.titleZh, "為何要選曆法")
        XCTAssertEqual(OnboardingCalendarWhy.whyZh, "依你戶籍／出生證明上的紀錄選")
        XCTAssertFalse(OnboardingCalendarWhy.whyEn.isEmpty)
        XCTAssertTrue(OnboardingCalendarWhy.lichunNoteZh.contains("立春"))
        XCTAssertTrue(OnboardingCalendarWhy.lichunMoreZh.contains("節氣"))
        XCTAssertEqual(OnboardingCalendarWhy.expandZh, "了解更多")
        XCTAssertTrue(OnboardingCalendarWhy.isCopySafe(OnboardingCalendarWhy.titleZh))
        XCTAssertTrue(OnboardingCalendarWhy.isCopySafe(OnboardingCalendarWhy.whyZh))
        XCTAssertTrue(OnboardingCalendarWhy.isCopySafe(OnboardingCalendarWhy.lichunNoteZh))
        XCTAssertTrue(OnboardingCalendarWhy.isCopySafe(OnboardingCalendarWhy.lichunMoreZh))
        for banned in OnboardingCalendarWhy.bannedFragments where banned.count > 2 {
            XCTAssertFalse(OnboardingCalendarWhy.whyZh.contains(banned))
            XCTAssertFalse(OnboardingCalendarWhy.lichunNoteZh.contains(banned))
        }
    }

    func testBannedFearFragmentsDetected() {
        XCTAssertFalse(OnboardingCalendarWhy.isCopySafe("選錯曆法會毀命運"))
        XCTAssertFalse(OnboardingCalendarWhy.isCopySafe("錯盤大凶"))
        XCTAssertTrue(OnboardingCalendarWhy.isCopySafe("依你戶籍上的紀錄選"))
    }

    func testLeapMonthMarkedFor2020() {
        XCTAssertEqual(LunarCalendarTable.leapMonth(year: 2020), 4)
        let options = LunarCalendarTable.monthOptions(year: 2020)
        XCTAssertTrue(options.contains(LunarMonthOption(month: 4, isLeap: true)))
        XCTAssertEqual(options.filter(\.isLeap).count, 1)
        XCTAssertEqual(options.first { $0.isLeap }?.labelZh, "閏4月")
        // Non-leap year has no 閏 option.
        XCTAssertNil(LunarCalendarTable.leapMonth(year: 2021))
        XCTAssertTrue(LunarCalendarTable.monthOptions(year: 2021).allSatisfy { !$0.isLeap })
    }

    func testLeapMonthFixtureConvertsToCivil() {
        // Engine fixture: 農曆 2020 閏四月初一 → 西曆 2020-05-23.
        let solar = LunarCalendarTable.lunarToSolar(year: 2020, month: 4, day: 1, isLeap: true)
        XCTAssertEqual(solar?.year, 2020)
        XCTAssertEqual(solar?.month, 5)
        XCTAssertEqual(solar?.day, 23)

        let nonLeap = LunarCalendarTable.lunarToSolar(year: 2020, month: 4, day: 1, isLeap: false)
        XCTAssertEqual(nonLeap?.year, 2020)
        XCTAssertEqual(nonLeap?.month, 4)
        XCTAssertEqual(nonLeap?.day, 23)

        let back = LunarCalendarTable.solarToLunar(year: 2020, month: 5, day: 23)
        XCTAssertEqual(back?.year, 2020)
        XCTAssertEqual(back?.month, 4)
        XCTAssertEqual(back?.day, 1)
        XCTAssertEqual(back?.isLeap, true)
    }

    func testSolarLunarRoundTripKnownDates() {
        let samples: [(Int, Int, Int)] = [
            (1990, 5, 15),
            (2000, 1, 1),
            (1900, 1, 31),
            (2023, 6, 6),
        ]
        for (y, m, d) in samples {
            guard let lunar = LunarCalendarTable.solarToLunar(year: y, month: m, day: d) else {
                XCTFail("solarToLunar failed for \(y)-\(m)-\(d)")
                continue
            }
            let solar = LunarCalendarTable.lunarToSolar(
                year: lunar.year,
                month: lunar.month,
                day: lunar.day,
                isLeap: lunar.isLeap
            )
            XCTAssertEqual(solar?.year, y)
            XCTAssertEqual(solar?.month, m)
            XCTAssertEqual(solar?.day, d)
        }
    }

    func testAccessibilitySummaryIncludesLeap() {
        XCTAssertEqual(
            OnboardingCalendarWhy.accessibilitySummaryZh(kind: .solar, isLeapMonth: false),
            "曆法西曆"
        )
        XCTAssertEqual(
            OnboardingCalendarWhy.accessibilitySummaryZh(kind: .lunar, isLeapMonth: false),
            "曆法農曆"
        )
        XCTAssertEqual(
            OnboardingCalendarWhy.accessibilitySummaryZh(kind: .lunar, isLeapMonth: true),
            "曆法農曆，閏月"
        )
    }

    func testLeapFlagInBirthPayload() {
        let profile = LocalUserProfile(
            gender: "female",
            birthYear: 2020,
            birthMonth: 4,
            birthDay: 1,
            birthHour: 12,
            birthMinute: 0,
            calendarKind: BirthCalendarKind.lunar.rawValue,
            isLeapMonth: true,
            birthTimePrecision: BirthTimePrecisionKind.shichen.rawValue
        )
        let request = profile.makeGenerateRequest()
        XCTAssertEqual(request.calendar, "lunar")
        XCTAssertEqual(request.isLeap, true)
        XCTAssertEqual(request.year, 2020)
        XCTAssertEqual(request.month, 4)
        XCTAssertEqual(request.day, 1)
    }
}
