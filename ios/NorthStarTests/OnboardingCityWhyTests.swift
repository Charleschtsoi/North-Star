import XCTest
@testable import NorthStar

/// NS-137 — 「為何要出生地」 why-first + searchable city (no forced GPS).
final class OnboardingCityWhyTests: XCTestCase {
    func testStepIndexAfterTime() {
        XCTAssertEqual(OnboardingCityWhy.onboardingStepIndex, 5)
        XCTAssertEqual(OnboardingGenderWhy.onboardingStepIndex, 3)
        XCTAssertLessThan(OnboardingGenderWhy.onboardingStepIndex, OnboardingCityWhy.onboardingStepIndex)
    }

    func testWhyFirstCopyMatchesNotion() {
        XCTAssertEqual(OnboardingCityWhy.titleZh, "為何要出生地")
        XCTAssertEqual(
            OnboardingCityWhy.whyZh,
            "出生地幫助校正真太陽時，讓靠近時辰交界的排盤更穩"
        )
        XCTAssertTrue(OnboardingCityWhy.whyZh.contains("真太陽時"))
        XCTAssertFalse(OnboardingCityWhy.whyEn.isEmpty)
        XCTAssertTrue(OnboardingCityWhy.isCopySafe(OnboardingCityWhy.titleZh))
        XCTAssertTrue(OnboardingCityWhy.isCopySafe(OnboardingCityWhy.whyZh))
        XCTAssertTrue(OnboardingCityWhy.isCopySafe(OnboardingCityWhy.gpsCTAZh))
        XCTAssertTrue(OnboardingCityWhy.isCopySafe(OnboardingCityWhy.gpsHintZh))
        for banned in OnboardingCityWhy.bannedFragments {
            XCTAssertFalse(OnboardingCityWhy.whyZh.contains(banned))
            XCTAssertFalse(OnboardingCityWhy.gpsHintZh.contains(banned))
        }
    }

    func testSearchWorksOfflineForTopCities() {
        XCTAssertGreaterThanOrEqual(BirthCity.searchablePresets.count, 12)
        XCTAssertEqual(BirthCity.search("台北").first?.id, "tp")
        XCTAssertEqual(BirthCity.search("Hong").first?.id, "hk")
        XCTAssertEqual(BirthCity.search("澳門").first?.id, "mc")
        XCTAssertEqual(BirthCity.search("Beijing").first?.id, "bj")
        XCTAssertEqual(BirthCity.search("").count, BirthCity.searchablePresets.count)
        XCTAssertFalse(BirthCity.searchablePresets.contains(where: \.isUnknown))
        XCTAssertTrue(BirthCity.unknown.isUnknown)
    }

    func testNearestCityHaversine() {
        let nearTaipei = BirthCity.nearest(latitude: 25.04, longitude: 121.56)
        XCTAssertEqual(nearTaipei.id, "tp")
        let nearHK = BirthCity.nearest(latitude: 22.3, longitude: 114.17)
        XCTAssertEqual(nearHK.id, "hk")
    }

    func testUnknownPlaceHonestyDoesNotInventCityClaim() {
        XCTAssertTrue(BirthPlaceHonestyPolicy.requiresHonesty(.unknown))
        XCTAssertFalse(BirthPlaceHonestyPolicy.requiresHonesty(.exact))
        XCTAssertFalse(BirthPlaceHonestyPolicy.requiresHonesty(.approx))
        let coords = BirthPlaceHonestyPolicy.engineCoordinates(
            precision: .unknown,
            city: .unknown
        )
        XCTAssertEqual(coords.latitude, BirthPlaceHonestyPolicy.enginePlaceholderLatitude)
        XCTAssertEqual(coords.longitude, BirthPlaceHonestyPolicy.enginePlaceholderLongitude)
        XCTAssertEqual(BirthCity.unknown.nameZh, "不詳")
        XCTAssertTrue(BirthPlaceHonestyCopy.isCopySafe(BirthPlaceHonestyCopy.noteZh))
        for banned in BirthPlaceHonestyCopy.bannedFragments {
            XCTAssertFalse(BirthPlaceHonestyCopy.noteZh.contains(banned))
        }
    }

    func testProfilePersistsPlacePrecisionAndKnownCoords() {
        let profile = LocalUserProfile()
        XCTAssertEqual(profile.birthPlacePrecision, BirthPlacePrecisionKind.unknown.rawValue)
        XCTAssertEqual(profile.cityId, BirthCity.unknown.id)

        let taipei = BirthCity.presets.first(where: { $0.id == "tp" })!
        profile.apply(city: taipei, placePrecision: .exact)
        XCTAssertEqual(profile.cityId, "tp")
        XCTAssertEqual(profile.cityNameZh, "台北")
        XCTAssertEqual(profile.latitude, 25.0330, accuracy: 0.0001)
        XCTAssertEqual(profile.longitude, 121.5654, accuracy: 0.0001)
        XCTAssertEqual(profile.birthPlacePrecision, "exact")

        profile.apply(city: .unknown, placePrecision: .unknown)
        XCTAssertEqual(profile.cityId, BirthCity.unknown.id)
        XCTAssertEqual(profile.birthPlacePrecision, "unknown")
        XCTAssertEqual(profile.latitude, BirthPlaceHonestyPolicy.enginePlaceholderLatitude)
    }

    func testDraftRoundTripIncludesPlacePrecision() {
        let defaults = UserDefaults(suiteName: "northstar.tests.cityWhy.\(UUID().uuidString)")!
        defer {
            OnboardingDraftStore.reset(defaults: defaults)
        }
        OnboardingDraftStore.save(
            displayName: "",
            gender: "female",
            calendarKind: .solar,
            birthDate: .now,
            lunarYear: 1990,
            lunarMonth: 1,
            lunarDay: 1,
            isLeapMonth: false,
            timePrecision: .shichen,
            birthHour: 12,
            birthMinute: 0,
            shichen: Shichen.containing(hour: 12),
            city: BirthCity.presets.first(where: { $0.id == "tp" })!,
            placePrecision: .exact,
            lastStep: 5,
            defaults: defaults
        )
        let draft = OnboardingDraftStore.draft(defaults: defaults)
        XCTAssertEqual(draft?.cityId, "tp")
        XCTAssertEqual(draft?.placePrecision, "exact")
        XCTAssertEqual(OnboardingDraftStore.resolveCity(id: draft!.cityId).nameZh, "台北")
        XCTAssertEqual(
            OnboardingDraftStore.resolvePlacePrecision(raw: draft?.placePrecision),
            .exact
        )
    }

    func testEnglishSecondaryPresent() {
        XCTAssertEqual(OnboardingCityWhy.title(language: .zhHant), OnboardingCityWhy.titleZh)
        XCTAssertEqual(OnboardingCityWhy.why(language: .en), OnboardingCityWhy.whyEn)
        XCTAssertFalse(OnboardingCityWhy.gpsCTAEn.isEmpty)
        XCTAssertFalse(BirthPlaceHonestyCopy.noteEn.isEmpty)
        XCTAssertFalse(BirthPlaceHonestyCopy.skipCTAEn.isEmpty)
    }
}
