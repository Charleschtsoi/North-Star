import XCTest
@testable import NorthStar

/// NS-123 — 「排盤用性別」 why-first + date-before-gender order.
final class OnboardingGenderWhyTests: XCTestCase {
    func testStepOrderDateBeforeGender() {
        XCTAssertEqual(OnboardingGenderWhy.birthDateStepIndex, 2)
        XCTAssertEqual(OnboardingGenderWhy.onboardingStepIndex, 3)
        XCTAssertLessThan(
            OnboardingGenderWhy.birthDateStepIndex,
            OnboardingGenderWhy.onboardingStepIndex
        )
        // Capture band for NS-122 draft still Date…定盤 (2…6).
        XCTAssertEqual(OnboardingDraft.minResumeStep, OnboardingGenderWhy.birthDateStepIndex)
        XCTAssertEqual(OnboardingDraft.maxResumeStep, 6)
    }

    func testWhyFirstCopyUsesPaiPanFraming() {
        XCTAssertEqual(OnboardingGenderWhy.titleZh, "排盤用性別")
        XCTAssertTrue(OnboardingGenderWhy.whyZh.contains("大運"))
        XCTAssertTrue(OnboardingGenderWhy.whyZh.contains("陰陽") || OnboardingGenderWhy.whyZh.contains("排盤"))
        XCTAssertFalse(OnboardingGenderWhy.titleZh.contains("你的性別"))
        XCTAssertTrue(OnboardingGenderWhy.isCopySafe(OnboardingGenderWhy.titleZh))
        XCTAssertTrue(OnboardingGenderWhy.isCopySafe(OnboardingGenderWhy.whyZh))
        XCTAssertTrue(OnboardingGenderWhy.isCopySafe(OnboardingGenderWhy.validationHintZh))
        for banned in OnboardingGenderWhy.bannedFragments {
            XCTAssertFalse(OnboardingGenderWhy.whyZh.contains(banned))
            XCTAssertFalse(OnboardingGenderWhy.validationHintZh.contains(banned))
        }
    }

    func testEngineValuesFemaleMaleOnly() {
        XCTAssertTrue(OnboardingGenderWhy.isEngineGender("female"))
        XCTAssertTrue(OnboardingGenderWhy.isEngineGender("male"))
        XCTAssertFalse(OnboardingGenderWhy.isEngineGender(""))
        XCTAssertFalse(OnboardingGenderWhy.isEngineGender("other"))
        XCTAssertFalse(OnboardingGenderWhy.isEngineGender("nonbinary"))
        XCTAssertEqual(OnboardingGenderWhy.engineValues, ["female", "male"])
        // Validation helper stays aligned with engine.
        XCTAssertTrue(OnboardingBirthValidation.isGenderSelected("female"))
        XCTAssertTrue(OnboardingBirthValidation.isGenderSelected("male"))
        XCTAssertFalse(OnboardingBirthValidation.isGenderSelected(""))
    }

    func testEnglishSecondaryPresent() {
        XCTAssertFalse(OnboardingGenderWhy.titleEn.isEmpty)
        XCTAssertFalse(OnboardingGenderWhy.whyEn.isEmpty)
        XCTAssertEqual(OnboardingGenderWhy.title(language: .zhHant), OnboardingGenderWhy.titleZh)
        XCTAssertEqual(OnboardingGenderWhy.why(language: .en), OnboardingGenderWhy.whyEn)
    }

    func testBannedStereotypeFragmentsDetected() {
        XCTAssertFalse(OnboardingGenderWhy.isCopySafe("女人運勢差所以選女"))
        XCTAssertFalse(OnboardingGenderWhy.isCopySafe("選錯性別會毀一生"))
        XCTAssertTrue(OnboardingGenderWhy.isCopySafe("排盤用性別 · 大運方向"))
    }
}
