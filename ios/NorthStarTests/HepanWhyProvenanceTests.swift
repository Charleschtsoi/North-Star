import XCTest
@testable import NorthStar

/// NS-133 — 合盤 「何以如此」 dual provenance for 相處節奏.
@MainActor
final class HepanWhyProvenanceTests: XCTestCase {
    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    private func sampleCompare(
        bazi: Int = 72,
        ziwei: Int = 58
    ) -> CompatibilityCompareDTO {
        CompatibilityCompareDTO(
            overallScore: (bazi + ziwei) / 2,
            baziScore: bazi,
            ziweiScore: ziwei,
            category: "友情",
            categoryScore: (bazi + ziwei) / 2,
            categories: ["愛情": 70, "友情": 71, "事業夥伴": 69],
            categoryLabels: ["愛情", "友情", "事業夥伴"],
            summaryZh: "八字 \(bazi) · 紫微 \(ziwei)"
        )
    }

    // MARK: - Control / dual bullets

    func testControlLabelIsCalmHeYiRuCi() {
        XCTAssertEqual(HepanWhyProvenance.SoftCopy.controlZh, "何以如此")
        XCTAssertFalse(HepanWhyProvenance.SoftCopy.controlEn.isEmpty)
        XCTAssertTrue(HepanWhyProvenance.isCalmControlLabel(HepanWhyProvenance.SoftCopy.controlZh))
        XCTAssertFalse(HepanWhyProvenance.isCalmControlLabel("揭開命運"))
        XCTAssertFalse(HepanWhyProvenance.isCalmControlLabel("不合該分手 88%"))
        XCTAssertFalse(HepanWhyProvenance.containsBannedFragment("何以如此"))
    }

    func testResolveShowsDualBaziAndZiweiBullets() {
        let content = HepanWhyProvenance.resolve(
            compare: sampleCompare(),
            friendId: "u1",
            friendUsername: "alice",
            lens: .friendship
        )
        XCTAssertEqual(content.bullets.count, 2)
        XCTAssertTrue(content.hasBazi)
        XCTAssertTrue(content.hasZiwei)
        XCTAssertTrue(content.showsDual)
        XCTAssertNil(content.softDivergeNoteZh)
        XCTAssertTrue(content.showsFull)
        XCTAssertTrue(content.allowsSelfChartHop)
        XCTAssertTrue(content.bullets[0].text.contains("八字"))
        XCTAssertTrue(content.bullets[1].text.contains("紫微"))
        XCTAssertFalse(content.agencyZh.isEmpty)
        XCTAssertTrue(content.agencyZh.contains("alice"))
        XCTAssertLessThanOrEqual(content.bullets[0].text.count, HepanWhyProvenance.maxCharsPerBullet + 1)
        XCTAssertLessThanOrEqual(content.bullets[1].text.count, HepanWhyProvenance.maxCharsPerBullet + 1)
    }

    func testSoftDivergeWhenOneSideThinNeverInvent() {
        let thin = HepanWhyProvenance.resolve(
            friendId: "u1",
            friendUsername: "alice",
            lens: .love,
            whyBazi: ("bazi.notice", "八字節奏偏留意——先聽完再說。"),
            whyZiwei: nil
        )
        XCTAssertEqual(thin.bullets.count, 1)
        XCTAssertTrue(thin.hasBazi)
        XCTAssertFalse(thin.hasZiwei)
        XCTAssertFalse(thin.showsDual)
        XCTAssertEqual(thin.softDivergeNoteZh, HepanWhyProvenance.SoftCopy.softDivergeZh)
        // Never invent a 紫微 bullet when missing.
        XCTAssertFalse(thin.bullets.contains { $0.system == .ziwei })
    }

    func testAgencyCopyUnderLensNoFatePercent() {
        let love = HepanWhyProvenance.resolve(
            compare: sampleCompare(bazi: 40, ziwei: 75),
            friendId: "u2",
            friendUsername: "bob",
            lens: .love
        )
        let blob = ([love.agencyZh] + love.bullets.map(\.text)).joined()
        XCTAssertFalse(blob.contains("%"))
        XCTAssertFalse(HepanWhyProvenance.containsBannedFragment(blob))
        XCTAssertFalse(blob.contains("不合該分手"))
        XCTAssertFalse(blob.contains("不合婚"))
        XCTAssertTrue(love.agencyZh.contains("bob") || love.agency(language: .en).contains("bob"))
        XCTAssertEqual(HepanWhyProvenance.SoftCopy.agencyLabelZh, "可以怎麼相處")
    }

    // MARK: - NS-119 summary scope / free / finite sheet

    func testRespectsSummaryScopeNeverBirthOrPalaceGrid() {
        let content = HepanWhyProvenance.resolve(
            compare: sampleCompare(),
            friendId: "u1",
            friendUsername: "alice",
            lens: .career
        )
        let blob = (content.bullets.map(\.text) + [content.agencyZh]).joined()
        XCTAssertTrue(HepanWhyProvenance.respectsSummaryScope(blob))
        XCTAssertFalse(blob.contains("birth_date"))
        XCTAssertFalse(blob.contains("birth_time"))
        XCTAssertFalse(blob.contains("十二宮網格"))
        XCTAssertFalse(blob.contains("年柱"))
        XCTAssertFalse(blob.contains("疾厄"))
    }

    func testFreeFullProvenanceAndSelfChartHopOnly() throws {
        XCTAssertEqual(HepanWhyProvenance.SoftCopy.freeNoteZh, "免費合盤同樣顯示完整何以如此")
        XCTAssertEqual(HepanWhyProvenance.SoftCopy.chartHopZh, "在命盤看看")

        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let viewURL = root.appendingPathComponent("NorthStar/Views/HepanWhyProvenanceView.swift")
        let source = try String(contentsOf: viewURL, encoding: .utf8)
        let codeOnly = source
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        XCTAssertFalse(codeOnly.contains("SoftPaywall"))
        XCTAssertFalse(codeOnly.contains("blur(radius: 8)"))
        XCTAssertFalse(codeOnly.contains("blur(radius: 12)"))
        XCTAssertTrue(source.contains(".sheet("))
        XCTAssertTrue(source.contains("hepanWhy.dismiss"))
        XCTAssertTrue(source.contains("onOpenSelfChart"))
        // Never deep-link friend full chart from why sheet.
        XCTAssertFalse(codeOnly.contains("showChartPeek = true"))
        XCTAssertFalse(codeOnly.contains("FriendChartPeek"))
    }

    func testMatchHomeWiresWhyNearWeatherAndTodayGlance() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let matchURL = root.appendingPathComponent("NorthStar/Views/MatchHomeView.swift")
        let source = try String(contentsOf: matchURL, encoding: .utf8)
        XCTAssertTrue(source.contains("HepanWhyProvenanceView"))
        XCTAssertTrue(source.contains("whyProvenance"))
        XCTAssertTrue(source.contains("trackHepanWhyOpen"))
        XCTAssertTrue(source.contains("trackHepanWhyComplete"))
        XCTAssertTrue(source.contains("trackHepanWhyDualShown"))
        XCTAssertTrue(source.contains("navigation.selectedTab = .charts"))

        let rhythmIdx = source.range(of: "HepanRhythmScoreView")!.lowerBound
        let whyIdx = source.range(of: "HepanWhyProvenanceView")!.lowerBound
        let todayIdx = source.range(of: "HepanTodayGlanceView")!.lowerBound
        XCTAssertTrue(rhythmIdx < whyIdx)
        XCTAssertTrue(whyIdx < todayIdx)
    }

    // MARK: - Analytics

    func testAnalyticsEventsOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.hepanWhyOpen.rawValue, HepanWhyProvenance.openEvent)
        XCTAssertEqual(AnalyticsEvent.hepanWhyComplete.rawValue, HepanWhyProvenance.completeEvent)
        XCTAssertEqual(AnalyticsEvent.hepanWhyDualShown.rawValue, HepanWhyProvenance.dualShownEvent)
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanWhyOpen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanWhyComplete))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanWhyDualShown))

        AnalyticsService.shared.trackHepanWhyOpen(friendId: "u1", lens: "友情", dualShown: true)
        AnalyticsService.shared.trackHepanWhyDualShown(friendId: "u1", lens: "友情")
        AnalyticsService.shared.trackHepanWhyComplete(friendId: "u1", lens: "友情")
        XCTAssertEqual(memory.count(of: .hepanWhyOpen), 1)
        XCTAssertEqual(memory.count(of: .hepanWhyDualShown), 1)
        XCTAssertEqual(memory.count(of: .hepanWhyComplete), 1)
    }

    func testSanitizeStripsBannedFragments() {
        XCTAssertTrue(HepanWhyProvenance.containsBannedFragment("今天大凶"))
        XCTAssertTrue(HepanWhyProvenance.containsBannedFragment("不合該分手"))
        let cleaned = HepanWhyProvenance.sanitize("今日大凶，不合該分手")
        XCTAssertFalse(cleaned.contains("大凶"))
        XCTAssertFalse(cleaned.contains("不合該分手"))
    }
}
