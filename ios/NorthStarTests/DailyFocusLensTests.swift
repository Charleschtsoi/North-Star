import XCTest
@testable import NorthStar

/// NS-130 — Daily 「今天我關心」 day-bound user focus lens.
@MainActor
final class DailyFocusLensTests: XCTestCase {
    private var memory: MemoryAnalyticsClient!
    private let dayKey = "2099-01-15"
    private var defaults: UserDefaults!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defaults = UserDefaults(suiteName: "DailyFocusLensTests.\(UUID().uuidString)")!
        DailyFocusLensStore.resetForTesting(dayKey: dayKey, defaults: defaults)
    }

    override func tearDown() async throws {
        DailyFocusLensStore.resetForTesting(dayKey: dayKey, defaults: defaults)
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
        defaults = nil
    }

    // MARK: - Domains = shipped meter set

    func testDomainsMatchShippedMeterSetNotSpecFinanceHealth() {
        let titles = DailyFocusLens.domains.map(\.titleZh)
        XCTAssertEqual(titles, ["事業", "感情", "體力", "心情"])
        XCTAssertFalse(titles.contains("財運"))
        XCTAssertFalse(titles.contains("健康"))
        XCTAssertEqual(DailyFocusLens.SoftCopy.titleZh, "今天我關心")
        XCTAssertTrue(DailyFocusLens.isCalmLabel(DailyFocusLens.SoftCopy.titleZh))
        XCTAssertFalse(DailyFocusLens.containsBannedFragment("今天我關心"))
        XCTAssertTrue(DailyFocusLens.containsBannedFragment("再不看會錯過焦點"))
        XCTAssertTrue(DailyFocusLens.containsBannedFragment("wrong focus yesterday"))
    }

    // MARK: - Default = engine focus; override day-keyed

    func testDefaultSelectionUsesEngineFocus() {
        let guidance = sampleGuidance(focus: "並肩")
        let engine = DailyWeatherScoreMapper.focusDomainID(
            focusTag: guidance.focus,
            categories: guidance.categories
        )
        XCTAssertEqual(engine, "love")
        XCTAssertEqual(
            DailyFocusLens.effectiveDomainID(from: guidance, userOverrideID: nil),
            "love"
        )
        XCTAssertFalse(
            DailyFocusLens.isUserOverrideActive(from: guidance, userOverrideID: nil)
        )
    }

    func testOverridePersistsForDayAndClearsOnEngineReselect() {
        let guidance = sampleGuidance(focus: "並肩")
        let engine = "love"

        DailyFocusLensStore.setOverrideDomainID(
            "career",
            dayKey: dayKey,
            engineDomainID: engine,
            defaults: defaults
        )
        XCTAssertEqual(
            DailyFocusLensStore.overrideDomainID(dayKey: dayKey, defaults: defaults),
            "career"
        )
        XCTAssertEqual(
            DailyFocusLens.effectiveDomainID(from: guidance, userOverrideID: "career"),
            "career"
        )
        XCTAssertTrue(
            DailyFocusLens.isUserOverrideActive(from: guidance, userOverrideID: "career")
        )

        // Selecting engine default clears sticky override.
        DailyFocusLensStore.setOverrideDomainID(
            "love",
            dayKey: dayKey,
            engineDomainID: engine,
            defaults: defaults
        )
        XCTAssertNil(
            DailyFocusLensStore.overrideDomainID(dayKey: dayKey, defaults: defaults)
        )

        // New ritual day key has no override.
        XCTAssertNil(
            DailyFocusLensStore.overrideDomainID(dayKey: "2099-01-16", defaults: defaults)
        )
    }

    // MARK: - Override emphasizes domain + free readability

    func testOverrideReemphasizesMeterAndKeepsFreeReadable() {
        let guidance = sampleGuidance(focus: "並肩")
        let meters = DailyWeatherScoreMapper.meters(
            from: guidance,
            isPremium: false,
            focusOverrideID: "mood"
        )
        XCTAssertEqual(meters.first(where: \.isFocus)?.id, "mood")
        XCTAssertEqual(meters.filter(\.isFocus).count, 1)
        XCTAssertTrue(meters.first(where: { $0.id == "mood" })?.isReadable == true)
        XCTAssertEqual(DailyWeatherScoreMapper.freeReadableCount(in: meters), 1)
        // Other meters stay secondary (not readable on free).
        XCTAssertTrue(meters.filter { $0.id != "mood" }.allSatisfy { !$0.isReadable })
        // Why-line still comes from that domain's category line.
        let why = meters.first(where: { $0.id == "mood" })!.whyLine
        XCTAssertTrue(why.contains("乙木") || why.contains("情緒"))
        XCTAssertFalse(DailyWeatherScoreMapper.containsBannedFragment(why))
    }

    // MARK: - Optional 宜忌 soft reorder

    func testAgencyPreferDomainReordersSoftTaggedPhrases() {
        let guidance = DailyGuidance(
            headline: "今天先安頓",
            body: "慢半拍也沒關係。",
            focus: "自持",
            doList: ["寫下界線", "把工作交付出去", "留白休息"],
            dontList: ["越解釋越求認同", "硬撐體力"],
            categories: sampleGuidance().categories,
            invitation: ""
        )
        let preferCareer = DailyAgencyOptionMapper.items(
            from: guidance,
            preferDomainID: "career"
        )
        XCTAssertEqual(preferCareer.choose.first?.phraseZh, "把工作交付出去")

        let preferEnergy = DailyAgencyOptionMapper.items(
            from: guidance,
            preferDomainID: "energy"
        )
        XCTAssertEqual(preferEnergy.choose.first?.phraseZh, "留白休息")
        XCTAssertEqual(preferEnergy.ease.first?.phraseZh, "硬撐體力")
    }

    // MARK: - Lead / FOMO guarantees (logic)

    func testOverrideDoesNotRewriteHeadlineLead() {
        let guidance = sampleGuidance(focus: "並肩")
        let before = guidance.headline
        _ = DailyWeatherScoreMapper.meters(
            from: guidance,
            isPremium: false,
            focusOverrideID: "career"
        )
        XCTAssertEqual(guidance.headline, before)
        XCTAssertFalse(DailyFocusLens.containsBannedFragment(guidance.headline))
        XCTAssertFalse(guidance.headline.contains("升級"))
        XCTAssertFalse(guidance.headline.contains("paywall"))
    }

    // MARK: - Analytics

    func testAnalyticsOutsideCoreFunnelAndTracksDomainProperty() {
        XCTAssertEqual(AnalyticsEvent.dailyFocusLensShown.rawValue, DailyFocusLens.shownEvent)
        XCTAssertEqual(AnalyticsEvent.dailyFocusLensChanged.rawValue, DailyFocusLens.changedEvent)
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyFocusLensShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyFocusLensChanged))

        XCTAssertTrue(
            DailyFocusLensStore.shouldFireShownAnalytics(dayKey: dayKey, defaults: defaults)
        )
        XCTAssertFalse(
            DailyFocusLensStore.shouldFireShownAnalytics(dayKey: dayKey, defaults: defaults)
        )

        AnalyticsService.shared.trackDailyFocusLensShown(domainId: "love")
        AnalyticsService.shared.trackDailyFocusLensChanged(domainId: "career")
        XCTAssertEqual(memory.count(of: .dailyFocusLensShown), 1)
        XCTAssertEqual(memory.count(of: .dailyFocusLensChanged), 1)
        let shown = memory.events.first { $0.event == .dailyFocusLensShown }
        XCTAssertEqual(shown?.properties[DailyFocusLens.domainPropertyKey], "love")
        let changed = memory.events.first { $0.event == .dailyFocusLensChanged }
        XCTAssertEqual(changed?.properties[DailyFocusLens.domainPropertyKey], "career")
    }

    // MARK: - Fixtures

    private func sampleGuidance(focus: String = "自持") -> DailyGuidance {
        DailyGuidance(
            headline: "今天先別急著說服別人",
            body: "力氣先留一點給自己。",
            focus: focus,
            doList: ["寫下界線"],
            dontList: ["越解釋越求認同"],
            categories: [
                .init(id: "career", title: "事業", score: 72, line: "少開會，把東西交出去。"),
                .init(id: "love", title: "感情", score: 58, line: "少辯贏，多聽完。"),
                .init(id: "energy", title: "體力", score: 64, line: "午后走走，別硬撐。"),
                .init(id: "mood", title: "心情", score: 80, line: "情緒來了就讓它來。"),
            ],
            invitation: "你，今天是乙木遇流日乙卯。",
            dayMasterLabelZh: "乙木",
            dayPillarLabel: "乙卯",
            tenGodZh: "比肩"
        )
    }
}
