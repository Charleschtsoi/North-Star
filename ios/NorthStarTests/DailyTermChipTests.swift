import XCTest
@testable import NorthStar

/// NS-95 — Daily 「這是什麼」 term chips → finite Explore explain.
@MainActor
final class DailyTermChipTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    // MARK: - AC: chips cap 3; prose readable without taps

    func testMatcherCapsAtThreeAndPrefersLongerAliases() {
        let prose = "今天廉貞化忌入你的夫妻宮，加上丙火沖壬水。別在今天談判感情的事。"
        let chips = DailyTermChipMatcher.match(in: prose, maxCount: 3)
        XCTAssertLessThanOrEqual(chips.count, 3)
        XCTAssertFalse(chips.isEmpty)
        // Longer 「化忌」 / 「夫妻宮」 / clash phrase should surface before short fragments.
        let displays = chips.map(\.display)
        XCTAssertTrue(displays.contains("化忌") || displays.contains("廉貞") || displays.contains("夫妻宮"))
        XCTAssertEqual(Set(displays).count, displays.count, "chips should be unique displays")
    }

    func testGuidanceChipHelperUsesInsightProse() {
        let guidance = DailyGuidance(
            headline: "廉貞化忌提醒你放慢",
            body: "夫妻宮的節奏今天適合覺察，不必硬談。",
            focus: "關係",
            doList: ["聽完再說"],
            dontList: ["催促承諾"],
            categories: [],
            invitation: "先安住自己。",
            dayMasterLabelZh: "壬水",
            dayPillarLabel: "丙午",
            tenGodZh: nil
        )
        let chips = DailyTermLibrary.chips(in: guidance)
        XCTAssertLessThanOrEqual(chips.count, DailyTermLibrary.maxChipsPerCard)
        XCTAssertTrue(chips.contains(where: { $0.display.contains("化忌") || $0.display.contains("夫妻") || $0.display.contains("廉貞") }))
    }

    // MARK: - AC: explain ≤120 繁中 + grounding + stub

    func testExplainBodiesWithinBudgetAndNoBannedCopy() {
        for body in DailyTermLibrary.allExplainBodiesZh {
            XCTAssertLessThanOrEqual(body.count, DailyTermLibrary.maxExplainZhCharacters)
            XCTAssertFalse(DailyTermLibrary.containsBannedFragment(body), body)
        }
    }

    func testExplainSheetHasGroundingWhenIdentityPresent() {
        let chip = DailyTermChip(glossaryKey: "bazi.day_master", display: "日主")
        let identity = DualIdentitySummary(
            dayMaster: "壬水",
            mingGongStars: ["紫微", "天府"],
            summary: "壬水 · 紫微天府",
            hasMingGongStars: true,
            birthFingerprint: nil
        )
        let explain = DailyTermLibrary.explain(
            for: chip,
            identity: identity,
            dayMasterLabelZh: "壬水"
        )
        XCTAssertEqual(explain.title, "日主")
        XCTAssertTrue(explain.isWithinLengthBudget)
        XCTAssertFalse(explain.isMissingStub)
        XCTAssertNotNil(explain.groundingZh)
        XCTAssertTrue(explain.groundingZh?.contains("在你盤上") == true || explain.groundingZh?.contains("日主") == true)
        XCTAssertEqual(explain.exploreModuleId, "day_master_wuxing")
    }

    func testMissingContentReturnsCalmStub() {
        let chip = DailyTermChip(glossaryKey: "missing.未知術語", display: "未知術語")
        let explain = DailyTermLibrary.explain(for: chip)
        XCTAssertTrue(explain.isMissingStub)
        XCTAssertEqual(explain.explainZh, DailyTermLibrary.missingStubZh)
        XCTAssertTrue(explain.explainZh.contains("之後會補上"))
        XCTAssertFalse(DailyTermLibrary.containsBannedFragment(explain.explainZh))
    }

    // MARK: - AC: VoiceOver chip label

    func testAccessibilityChipLabelFormat() {
        let label = DailyTermChipL10n.accessibilityChipLabel(term: "化忌")
        XCTAssertEqual(label, "這是什麼：化忌")
    }

    // MARK: - AC: learn-more reuses NS-69 glossary_key routing

    func testLearnMoreKeysReuseChartExploreCatalog() {
        let chip = DailyTermChip(glossaryKey: "ziwei.sihua.化忌", display: "化忌")
        let explain = DailyTermLibrary.explain(for: chip)
        XCTAssertEqual(explain.glossaryKey, "ziwei.sihua.化忌")
        XCTAssertEqual(explain.exploreModuleId, "sihua_intro")
        let catalog = ChartExploreCatalog.term(forKey: explain.glossaryKey)
        XCTAssertNotNil(catalog)
        XCTAssertEqual(catalog?.exploreModuleId, "sihua_intro")
        XCTAssertEqual(DailyTermChipL10n.learnMoreCTA(language: .zhHant), "學多一點")
        XCTAssertEqual(DailyTermChipL10n.learnMoreCTA(language: .en), "Learn a bit more")
    }

    // MARK: - AC: analytics outside coreFunnel

    func testAnalyticsEventsOutsideCoreFunnel() {
        AnalyticsService.shared.trackDailyTermChipTap(glossaryKey: "ziwei.sihua.化忌", term: "化忌")
        AnalyticsService.shared.trackDailyTermSheetDismiss(glossaryKey: "ziwei.sihua.化忌", term: "化忌")
        AnalyticsService.shared.trackDailyTermToExplore(
            glossaryKey: "ziwei.sihua.化忌",
            term: "化忌",
            exploreModuleId: "sihua_intro"
        )
        let names = memory.events.map(\.name)
        XCTAssertTrue(names.contains(AnalyticsEvent.dailyTermChipTap.rawValue))
        XCTAssertTrue(names.contains(AnalyticsEvent.dailyTermSheetDismiss.rawValue))
        XCTAssertTrue(names.contains(AnalyticsEvent.dailyTermToExplore.rawValue))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyTermChipTap))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyTermSheetDismiss))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyTermToExplore))
    }

    // MARK: - AC: no unread / auto-chain chrome in copy bank

    func testNoUnreadOrAutoChainCopy() {
        XCTAssertFalse(DailyTermChipL10n.string(DailyTermChipKeys.missingStub).contains("未讀"))
        XCTAssertFalse(DailyTermLibrary.missingStubZh.contains("5 unread"))
        XCTAssertEqual(DailyTermLibrary.maxChipsPerCard, 3)
    }
}
