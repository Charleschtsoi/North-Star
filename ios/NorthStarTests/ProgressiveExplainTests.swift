import XCTest
@testable import NorthStar

/// NS-134 — 「白話先 · 想學再說」 progressive jargon disclosure.
@MainActor
final class ProgressiveExplainTests: XCTestCase {
    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        ProgressiveExplain.DepthPreference.shared.resetSession()
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        ProgressiveExplain.DepthPreference.shared.resetSession()
        memory = nil
    }

    // MARK: - 白話 default / length / ban list

    func testPlainDefaultsWithinEightyWordsAndNoBannedCopy() {
        let chip = DailyTermChip(glossaryKey: "ziwei.sihua.化忌", display: "化忌")
        let explain = DailyTermLibrary.explain(for: chip)
        let content = ProgressiveExplain.fromDailyTerm(explain)
        XCTAssertTrue(content.isWithinPlainBudget)
        XCTAssertLessThanOrEqual(content.plainWordCount, ProgressiveExplain.maxPlainWords)
        XCTAssertFalse(ProgressiveExplain.containsBannedFragment(content.plainZh))
        XCTAssertEqual(ProgressiveExplain.SoftCopy.expandZh, "想學再說")
        XCTAssertEqual(ProgressiveExplain.SoftCopy.expandEn, "Learn the terms")
    }

    func testWordCountCountsCJKAsWords() {
        XCTAssertEqual(ProgressiveExplain.wordCount("日主壬水"), 4)
        XCTAssertEqual(ProgressiveExplain.wordCount("plain English words"), 3)
        XCTAssertEqual(ProgressiveExplain.wordCount("化忌像一盞提醒燈"), 8)
    }

    func testSanitizeStripsBannedFragments() {
        let dirty = "今天適合放慢，不要大凶也不要保證發財"
        let clean = ProgressiveExplain.sanitize(dirty)
        XCTAssertFalse(clean.contains("大凶"))
        XCTAssertFalse(clean.contains("保證發財"))
    }

    // MARK: - Expand / placement / fallback

    func testExpandedCitesPlacementWhenAvailable() {
        let chip = DailyTermChip(glossaryKey: "ziwei.palace.命宮", display: "命宮")
        let identity = DualIdentitySummary(
            dayMaster: "壬水",
            mingGongStars: ["貪狼"],
            summary: "壬水 · 貪狼",
            hasMingGongStars: true,
            birthFingerprint: nil
        )
        let explain = DailyTermLibrary.explain(for: chip, identity: identity)
        let content = ProgressiveExplain.fromDailyTerm(explain)
        XCTAssertEqual(content.termDetails.count, 1)
        let detail = try XCTUnwrap(content.termDetails.first)
        XCTAssertTrue(detail.hasPlacement)
        XCTAssertTrue(detail.placementZh?.contains(ProgressiveExplain.SoftCopy.placementPrefixZh) == true)
        XCTAssertFalse(detail.mechanicZh.isEmpty)
    }

    func testMissingPlacementFallsBackToGlossaryAndPathLinks() {
        let chip = DailyTermChip(glossaryKey: "ziwei.sihua.化忌", display: "化忌")
        let explain = DailyTermLibrary.explain(for: chip, identity: nil)
        let content = ProgressiveExplain.fromDailyTerm(explain)
        let detail = try XCTUnwrap(content.termDetails.first)
        // Without chart identity, placement may still be nil — glossary key remains.
        XCTAssertEqual(detail.glossaryKey, "ziwei.sihua.化忌")
        XCTAssertEqual(detail.exploreModuleId, "sihua_intro")
    }

    // MARK: - Session preference (cold open = 白話)

    func testColdOpenNeverForcesJargonThenRemembersSessionMode() {
        let pref = ProgressiveExplain.DepthPreference.shared
        XCTAssertTrue(pref.isColdOpen)
        XCTAssertEqual(pref.lastMode, .plain)
        XCTAssertFalse(pref.initialExpanded)

        pref.record(.terms)
        XCTAssertFalse(pref.isColdOpen)
        XCTAssertEqual(pref.lastMode, .terms)
        XCTAssertTrue(pref.initialExpanded)

        pref.record(.plain)
        XCTAssertFalse(pref.initialExpanded)

        pref.resetSession()
        XCTAssertTrue(pref.isColdOpen)
        XCTAssertFalse(pref.initialExpanded)
    }

    // MARK: - Dual-system 白話 first, 術語 separate

    func testDualSystemPlainFirstThenSeparateTermLenses() {
        var content = ProgressiveExplain.fromChartInterpretation(
            target: "star",
            starNameZh: "貪狼",
            palaceNameZh: "命宮",
            plainZh: "貪狼落在命宮——今天適合向內好奇，而不是向外硬推。",
            plainEn: "Tan Lang in Life palace — curious inward, not pushy outward.",
            brightnessZh: "旺"
        )
        content = ProgressiveExplain.withBaziLens(content, dayMasterZh: "壬水")
        XCTAssertTrue(content.isDualSystem)
        XCTAssertTrue(content.hasBaziAndZiweiTerms)
        XCTAssertTrue(content.isWithinPlainBudget)
        XCTAssertFalse(ProgressiveExplain.containsBannedFragment(content.plainZh))
        let bazi = content.termDetails.filter { $0.system == .bazi }
        let ziwei = content.termDetails.filter { $0.system == .ziwei }
        XCTAssertEqual(bazi.count, 1)
        XCTAssertGreaterThanOrEqual(ziwei.count, 1)
        XCTAssertTrue(bazi[0].termZh.contains("日主"))
    }

    // MARK: - Analytics outside coreFunnel

    func testAnalyticsExpandTimeAndReturnOutsideCoreFunnel() {
        AnalyticsService.shared.trackExplainExpand(
            surface: "daily_term",
            glossaryKey: "ziwei.sihua.化忌",
            system: "ziwei"
        )
        AnalyticsService.shared.trackExplainTimeOnCard(surface: "daily_term", seconds: 12)
        AnalyticsService.shared.trackExplainReturnExplore24h(
            surface: "daily_term",
            glossaryKey: "ziwei.sihua.化忌"
        )
        let names = memory.events.map(\.name)
        XCTAssertTrue(names.contains(AnalyticsEvent.explainExpand.rawValue))
        XCTAssertTrue(names.contains(AnalyticsEvent.explainTimeOnCard.rawValue))
        XCTAssertTrue(names.contains(AnalyticsEvent.explainReturnExplore24h.rawValue))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.explainExpand))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.explainTimeOnCard))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.explainReturnExplore24h))
    }

    // MARK: - Soft copy bans / no XP

    func testExpandCopyIsAgencyNotMarketplace() {
        XCTAssertFalse(ProgressiveExplain.containsBannedFragment(ProgressiveExplain.SoftCopy.expandZh))
        XCTAssertTrue(ProgressiveExplain.containsBannedFragment("升級解鎖術語"))
        XCTAssertTrue(ProgressiveExplain.containsBannedFragment("開運商品"))
        for ban in ["XP", "streak", "FOMO", "開運商品"] {
            XCTAssertTrue(ProgressiveExplain.bannedFragments.contains(ban))
        }
    }
}

private extension ProgressiveExplain.Content {
    var hasBaziAndZiweiTerms: Bool {
        termDetails.contains { $0.system == .bazi } && termDetails.contains { $0.system == .ziwei }
    }
}
