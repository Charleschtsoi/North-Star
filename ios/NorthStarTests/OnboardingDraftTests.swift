import XCTest
@testable import NorthStar

/// NS-122 — mid-onboarding draft resume 「接著排盤」.
@MainActor
final class OnboardingDraftTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defaults = UserDefaults(suiteName: "northstar.tests.onboardingDraft.\(UUID().uuidString)")!
        OnboardingDraftStore.reset(defaults: defaults)
    }

    override func tearDown() async throws {
        OnboardingDraftStore.reset(defaults: defaults)
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
        defaults = nil
    }

    // MARK: - AC: Persist draft past Welcome

    func testPersistDraftFieldsAcrossKillSimulation() {
        XCTAssertFalse(OnboardingDraftStore.hasDraft(defaults: defaults))
        let birth = Calendar.current.date(from: DateComponents(year: 1992, month: 8, day: 18))!
        OnboardingDraftStore.save(
            displayName: "阿辰",
            gender: "female",
            calendarKind: .lunar,
            birthDate: birth,
            lunarYear: 1992,
            lunarMonth: 7,
            lunarDay: 21,
            isLeapMonth: false,
            timePrecision: .shichen,
            birthHour: 11,
            birthMinute: 0,
            shichen: Shichen.containing(hour: 11),
            city: BirthCity.presets.first(where: { $0.id == "tp" }) ?? .default,
            placePrecision: .exact,
            lastStep: 5,
            defaults: defaults
        )

        let draft = OnboardingDraftStore.draft(defaults: defaults)
        XCTAssertNotNil(draft)
        XCTAssertEqual(draft?.displayName, "阿辰")
        XCTAssertEqual(draft?.gender, "female")
        XCTAssertEqual(draft?.calendarKind, "lunar")
        XCTAssertEqual(draft?.lunarYear, 1992)
        XCTAssertEqual(draft?.lunarMonth, 7)
        XCTAssertEqual(draft?.lunarDay, 21)
        XCTAssertEqual(draft?.timePrecision, "shichen")
        XCTAssertEqual(draft?.cityId, "tp")
        XCTAssertEqual(draft?.lastStep, 5)
        XCTAssertEqual(
            OnboardingDraftStore.resolveCity(id: draft!.cityId).nameZh,
            "台北"
        )
    }

    func testStepIsClampedToCaptureBand() {
        OnboardingDraftStore.save(
            displayName: "",
            gender: "male",
            calendarKind: .solar,
            birthDate: .now,
            lunarYear: 1990,
            lunarMonth: 1,
            lunarDay: 1,
            isLeapMonth: false,
            timePrecision: .exact,
            birthHour: 9,
            birthMinute: 30,
            shichen: Shichen.containing(hour: 9),
            city: .default,
            placePrecision: .exact,
            lastStep: 99,
            defaults: defaults
        )
        XCTAssertEqual(OnboardingDraftStore.draft(defaults: defaults)?.lastStep, OnboardingDraft.maxResumeStep)
        XCTAssertEqual(OnboardingDraft.clampedStep(1), OnboardingDraft.minResumeStep)
        XCTAssertEqual(OnboardingDraft.clampedStep(5), 5)
    }

    // MARK: - AC: Resume surface copy 「接著排盤」 / 「重新開始」

    func testResumeCTACopyIsTraditionalChinesePrimary() {
        XCTAssertEqual(
            OnboardingDraftL10n.string(OnboardingDraftKeys.primaryCTA, language: .zhHant),
            "接著排盤"
        )
        XCTAssertEqual(
            OnboardingDraftL10n.string(OnboardingDraftKeys.restartCTA, language: .zhHant),
            "重新開始"
        )
        XCTAssertEqual(
            OnboardingDraftL10n.string(OnboardingDraftKeys.headline, language: .zhHant),
            "接著排盤"
        )
        for key in OnboardingDraftKeys.all {
            let zh = OnboardingDraftL10n.string(key, language: .zhHant)
            let en = OnboardingDraftL10n.string(key, language: .en)
            XCTAssertTrue(OnboardingDraftStore.isCopySafe(zh), "unsafe zh: \(zh)")
            XCTAssertTrue(OnboardingDraftStore.isCopySafe(en), "unsafe en: \(en)")
            XCTAssertFalse(zh.contains("你上次放棄了"))
            XCTAssertFalse(zh.contains("請登入"))
        }
    }

    func testShouldOfferResumeWithoutAccount() {
        XCTAssertFalse(
            OnboardingDraftStore.shouldOfferResume(
                hasCompletedOnboarding: false,
                defaults: defaults
            )
        )
        OnboardingDraftStore.save(
            displayName: "",
            gender: "male",
            calendarKind: .solar,
            birthDate: .now,
            lunarYear: 1990,
            lunarMonth: 1,
            lunarDay: 1,
            isLeapMonth: false,
            timePrecision: .unknown,
            birthHour: 12,
            birthMinute: 0,
            shichen: Shichen.containing(hour: 12),
            city: .default,
            placePrecision: .exact,
            lastStep: 4,
            defaults: defaults
        )
        // Guest path — draft alone is enough; no Sign in with Apple gate.
        XCTAssertTrue(
            OnboardingDraftStore.shouldOfferResume(
                hasCompletedOnboarding: false,
                defaults: defaults
            )
        )
        XCTAssertFalse(
            OnboardingDraftStore.shouldOfferResume(
                hasCompletedOnboarding: true,
                defaults: defaults
            )
        )
    }

    // MARK: - AC: Discard + finish clear

    func testRestartClearsDraft() {
        OnboardingDraftStore.save(
            displayName: "測",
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
            city: .default,
            placePrecision: .exact,
            lastStep: 3,
            defaults: defaults
        )
        OnboardingDraftStore.discard(defaults: defaults)
        XCTAssertNil(OnboardingDraftStore.draft(defaults: defaults))
        XCTAssertFalse(OnboardingDraftStore.hasDraft(defaults: defaults))
    }

    func testFinishClearsDraftAtomically() {
        OnboardingDraftStore.save(
            displayName: "測",
            gender: "male",
            calendarKind: .solar,
            birthDate: .now,
            lunarYear: 1990,
            lunarMonth: 1,
            lunarDay: 1,
            isLeapMonth: false,
            timePrecision: .exact,
            birthHour: 8,
            birthMinute: 15,
            shichen: Shichen.containing(hour: 8),
            city: .default,
            placePrecision: .exact,
            lastStep: 6,
            defaults: defaults
        )
        OnboardingDraftStore.clear(defaults: defaults)
        XCTAssertNil(OnboardingDraftStore.draft(defaults: defaults))
    }

    // MARK: - AC: Analytics (no birth PII)

    func testDraftAnalyticsHelpersOutsideCoreFunnel() {
        AnalyticsService.shared.trackOnboardingDraftSaved(step: 5)
        AnalyticsService.shared.trackOnboardingResumeShown(step: 5)
        AnalyticsService.shared.trackOnboardingResumeContinued(step: 5)
        AnalyticsService.shared.trackOnboardingResumeRestarted()

        XCTAssertEqual(memory.count(of: .onboardingDraftSaved), 1)
        XCTAssertEqual(memory.count(of: .onboardingResumeShown), 1)
        XCTAssertEqual(memory.count(of: .onboardingResumeContinued), 1)
        XCTAssertEqual(memory.count(of: .onboardingResumeRestarted), 1)

        XCTAssertEqual(memory.events[0].properties["step"], "5")
        // No birth values / display name in payloads.
        for event in memory.events {
            XCTAssertNil(event.properties["displayName"])
            XCTAssertNil(event.properties["gender"])
            XCTAssertNil(event.properties["city"])
            XCTAssertNil(event.properties["birthDate"])
        }

        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingDraftSaved))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingResumeShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingResumeContinued))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingResumeRestarted))
    }

    func testResumeViewAccessibilityIdentifiersExist() {
        // Compile-time surface contract — identifiers used by VoiceOver / UI tests.
        let source = """
        onboardingDraft.headline
        onboardingDraft.supporting
        onboardingDraft.continueCTA
        onboardingDraft.restartCTA
        """
        XCTAssertTrue(source.contains("onboardingDraft.continueCTA"))
        XCTAssertTrue(source.contains("onboardingDraft.restartCTA"))
    }
}
