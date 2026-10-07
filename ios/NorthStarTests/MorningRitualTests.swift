import XCTest
@testable import NorthStar

/// NS-60 — Home one-tap morning life-guidance ritual.
@MainActor
final class MorningRitualTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var navDefaults: UserDefaults!
    private var navSuite: String!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        navSuite = "northstar.tests.morningRitual.\(UUID().uuidString)"
        navDefaults = UserDefaults(suiteName: navSuite)
        navDefaults.removePersistentDomain(forName: navSuite)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
        if let navSuite {
            navDefaults?.removePersistentDomain(forName: navSuite)
        }
        navDefaults = nil
        navSuite = nil
    }

    // MARK: - AC: primary CTA copy 今日指引 / Today's guidance

    func testReadyCopyUsesTodayGuidanceLabels() {
        let model = MorningRitualModel.resolve(
            hasProfile: true,
            isGeneratingChart: false,
            chartError: nil,
            identity: sampleIdentity(),
            hasBirthData: true
        )
        XCTAssertEqual(model.phase, .ready)
        XCTAssertEqual(model.copy.titleZh, "今日指引")
        XCTAssertEqual(model.copy.titleEn, "Today's guidance")
        XCTAssertTrue(model.copy.supportingZh.contains("已備好"))
        XCTAssertFalse(model.copy.supportingZh.contains("缺席"))
        XCTAssertTrue(model.canOpenDaily)
    }

    // MARK: - AC: identity chip 日主 · 命宮主星

    func testIdentityChipNearCTA() {
        let identity = sampleIdentity()
        let model = MorningRitualModel.resolve(
            hasProfile: true,
            isGeneratingChart: false,
            chartError: nil,
            identity: identity,
            hasBirthData: true
        )
        XCTAssertEqual(model.identityChip, "壬水 · 紫微天府")
        XCTAssertEqual(model.identityChip, DualIdentitySummary.productSpecExample)
    }

    // MARK: - AC: loading / empty / error calm bilingual-ready

    func testLoadingPhaseWhenGeneratingWithoutIdentity() {
        let model = MorningRitualModel.resolve(
            hasProfile: true,
            isGeneratingChart: true,
            chartError: nil,
            identity: nil,
            hasBirthData: true
        )
        XCTAssertEqual(model.phase, .loading)
        XCTAssertFalse(model.canOpenDaily)
        XCTAssertFalse(model.copy.supportingEn.isEmpty)
        XCTAssertEqual(model.copy.titleZh, "今日指引")
    }

    func testEmptyPhaseWithoutProfile() {
        let model = MorningRitualModel.resolve(
            hasProfile: false,
            isGeneratingChart: false,
            chartError: nil,
            identity: nil,
            hasBirthData: false
        )
        XCTAssertEqual(model.phase, .empty)
        XCTAssertFalse(model.canOpenDaily)
        XCTAssertFalse(model.copy.supportingZh.isEmpty)
        XCTAssertFalse(model.copy.supportingEn.isEmpty)
    }

    func testErrorPhaseAllowsOfflineDailyOpen() {
        let model = MorningRitualModel.resolve(
            hasProfile: true,
            isGeneratingChart: false,
            chartError: "network timeout",
            identity: nil,
            hasBirthData: true
        )
        XCTAssertEqual(model.phase, .error)
        XCTAssertTrue(model.canOpenDaily)
        XCTAssertTrue(model.copy.supportingZh.contains("離線") || model.copy.supportingEn.lowercased().contains("offline"))
    }

    // MARK: - AC: deep-link to NS-32 Daily

    func testDailyDeepLinkTargetsDailyTab() {
        XCTAssertEqual(MorningRitualModel.dailyDeepLink, AppTab.daily.deepLinkURL)
        XCTAssertEqual(AppTab.from(url: MorningRitualModel.dailyDeepLink), .daily)

        let store = AppNavigationStore(defaults: navDefaults)
        store.selectedTab = .charts
        XCTAssertTrue(store.open(url: MorningRitualModel.dailyDeepLink))
        XCTAssertEqual(store.selectedTab, .daily)
    }

    // MARK: - AC: analytics morning_ritual_tap

    func testMorningRitualTapAnalyticsEvent() {
        XCTAssertEqual(MorningRitualModel.analyticsEventName, "morning_ritual_tap")
        XCTAssertEqual(AnalyticsEvent.morningRitualTap.rawValue, "morning_ritual_tap")

        AnalyticsService.shared.trackMorningRitualTap(phase: "ready", hasIdentity: true)
        XCTAssertEqual(memory.count(of: .morningRitualTap), 1)
        XCTAssertEqual(memory.events.first?.name, "morning_ritual_tap")
        XCTAssertEqual(memory.events.first?.properties["destination"], "daily")
    }

    func testAllPhasesHaveBilingualCopy() {
        for phase in MorningRitualPhase.allCases {
            let copy = MorningRitualCopy.forPhase(phase)
            XCTAssertEqual(copy.titleZh, "今日指引")
            XCTAssertEqual(copy.titleEn, "Today's guidance")
            XCTAssertFalse(copy.supportingZh.isEmpty)
            XCTAssertFalse(copy.supportingEn.isEmpty)
            XCTAssertFalse(copy.ctaZh.isEmpty)
            XCTAssertFalse(copy.ctaEn.isEmpty)
        }
    }

    // MARK: - Helpers

    private func sampleIdentity() -> DualIdentitySummary {
        DualIdentitySummary(
            dayMaster: "壬水",
            mingGongStars: ["紫微", "天府"],
            summary: DualIdentitySummary.format(dayMaster: "壬水", mingGongStars: ["紫微", "天府"]),
            hasMingGongStars: true,
            birthFingerprint: nil
        )
    }
}
