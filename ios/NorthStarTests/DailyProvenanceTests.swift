import XCTest
@testable import NorthStar

/// NS-102 — Daily 「何以如此」 dual provenance (八字×紫微 grounding).
@MainActor
final class DailyProvenanceTests: XCTestCase {
    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    // MARK: - Control label

    func testControlLabelIsCalmHeYiRuCi() {
        XCTAssertEqual(DailyProvenance.SoftCopy.controlZh, "何以如此")
        XCTAssertFalse(DailyProvenance.SoftCopy.controlEn.isEmpty)
        XCTAssertTrue(DailyProvenance.isCalmControlLabel(DailyProvenance.SoftCopy.controlZh))
        XCTAssertFalse(DailyProvenance.isCalmControlLabel("揭開命運"))
        XCTAssertFalse(DailyProvenance.containsBannedFragment("何以如此"))
    }

    // MARK: - Resolve ≤2 lines from existing fields

    func testResolveBuildsTwoGroundingLinesFromExistingFields() {
        let guidance = DailyGuidance(
            headline: "今天先別急著說服別人",
            body: "力氣先留一點給自己。",
            focus: "自持",
            doList: [],
            dontList: [],
            categories: [],
            invitation: "",
            dayMasterLabelZh: "壬水",
            dayPillarLabel: "甲子",
            tenGodZh: "偏財"
        )
        let content = DailyProvenance.resolve(
            guidance: guidance,
            ziweiPalaceCue: "今日流日入夫妻宮",
            language: .zhHant
        )
        XCTAssertEqual(content.lines.count, 2)
        XCTAssertTrue(content.hasBazi)
        XCTAssertTrue(content.hasZiwei)
        XCTAssertTrue(content.lines[0].text.contains("壬水"))
        XCTAssertTrue(content.lines[0].text.contains("甲子"))
        XCTAssertTrue(content.lines[1].text.contains("夫妻宮"))
        XCTAssertLessThanOrEqual(content.lines[0].text.count, DailyProvenance.maxCharsPerLine + 1)
        XCTAssertLessThanOrEqual(content.lines[1].text.count, DailyProvenance.maxCharsPerLine + 1)
    }

    func testMissingFieldsHideLineWithoutInventing() {
        let guidance = DailyGuidance(
            headline: "先安頓自己",
            body: "慢半拍也沒關係。",
            focus: "自持",
            doList: [],
            dontList: [],
            categories: [],
            invitation: ""
            // no dayMaster / dayPillar
        )
        let emptyCue = DailyProvenance.resolve(
            guidance: guidance,
            ziweiPalaceCue: nil,
            language: .zhHant
        )
        XCTAssertTrue(emptyCue.isEmpty)

        let ziweiOnly = DailyProvenance.resolve(
            guidance: guidance,
            ziweiPalaceCue: "今日流日入財帛宮",
            language: .zhHant
        )
        XCTAssertEqual(ziweiOnly.lines.count, 1)
        XCTAssertFalse(ziweiOnly.hasBazi)
        XCTAssertTrue(ziweiOnly.hasZiwei)
    }

    func testNoJargonGridInProvenanceText() {
        let guidance = sampleGuidance()
        let content = DailyProvenance.resolve(
            guidance: guidance,
            ziweiPalaceCue: "今日流日入命宮",
            language: .zhHant
        )
        let blob = content.lines.map(\.text).joined()
        // No full 四柱 / 十二宮 dump inside provenance.
        XCTAssertFalse(blob.contains("年柱"))
        XCTAssertFalse(blob.contains("月柱"))
        XCTAssertFalse(blob.contains("時柱"))
        XCTAssertFalse(blob.contains("十二宮"))
        XCTAssertFalse(blob.contains("疾厄"))
        XCTAssertFalse(blob.contains("遷移"))
    }

    // MARK: - Ban list / free readable

    func testSanitizeStripsBannedFragments() {
        XCTAssertTrue(DailyProvenance.containsBannedFragment("今天大凶"))
        XCTAssertTrue(DailyProvenance.containsBannedFragment("再不看會後悔"))
        let cleaned = DailyProvenance.sanitize("今日大凶，再不看會錯過")
        XCTAssertFalse(cleaned.contains("大凶"))
        XCTAssertFalse(cleaned.contains("再不看會"))
    }

    func testFreeTierReadableNoFearControl() throws {
        XCTAssertEqual(DailyProvenance.SoftCopy.freeReadableNoteZh, "免費可讀")
        XCTAssertFalse(DailyProvenance.SoftCopy.controlZh.contains("揭開命運"))

        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let viewURL = root.appendingPathComponent("NorthStar/Views/DailyProvenanceView.swift")
        let source = try String(contentsOf: viewURL, encoding: .utf8)
        let codeOnly = source
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        XCTAssertFalse(codeOnly.contains("SoftPaywall"))
        // Never use blur as a fear teaser (radius 0 is OK as an explicit guard).
        XCTAssertFalse(codeOnly.contains("blur(radius: 8)"))
        XCTAssertFalse(codeOnly.contains("blur(radius: 12)"))
        XCTAssertTrue(source.contains("@State private var expanded = false"))
    }

    // MARK: - Analytics outside coreFunnel

    func testAnalyticsEventsOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.dailyProvenanceOpen.rawValue, "daily_provenance_open")
        XCTAssertEqual(AnalyticsEvent.dailyProvenanceBaziView.rawValue, "daily_provenance_bazi_view")
        XCTAssertEqual(AnalyticsEvent.dailyProvenanceZiweiView.rawValue, "daily_provenance_ziwei_view")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyProvenanceOpen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyProvenanceBaziView))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyProvenanceZiweiView))

        AnalyticsService.shared.trackDailyProvenanceOpen(hasBazi: true, hasZiwei: true)
        AnalyticsService.shared.trackDailyProvenanceBaziView()
        AnalyticsService.shared.trackDailyProvenanceZiweiView()
        XCTAssertEqual(memory.count(of: .dailyProvenanceOpen), 1)
        XCTAssertEqual(memory.count(of: .dailyProvenanceBaziView), 1)
        XCTAssertEqual(memory.count(of: .dailyProvenanceZiweiView), 1)
    }

    func testDailyHomeWiresProvenanceBelowFold() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let dailyURL = root.appendingPathComponent("NorthStar/Views/DailyHomeView.swift")
        let source = try String(contentsOf: dailyURL, encoding: .utf8)
        XCTAssertTrue(source.contains("DailyProvenanceView"))
        XCTAssertTrue(source.contains("provenanceSection"))
        XCTAssertTrue(source.contains("depthBelowFold"))
        // Provenance must not live inside hero (preserves NS-99 skim).
        let heroStart = try XCTUnwrap(source.range(of: "private func hero("))
        let heroEnd = try XCTUnwrap(source.range(of: "private func depthBelowFold", range: heroStart.upperBound..<source.endIndex))
        let heroBody = String(source[heroStart.lowerBound..<heroEnd.lowerBound])
        XCTAssertFalse(heroBody.contains("DailyProvenanceView"))
        XCTAssertFalse(heroBody.contains("何以如此"))
    }

    // MARK: - Helpers

    private func sampleGuidance() -> DailyGuidance {
        DailyGuidance(
            headline: "先對自己說一句真話",
            body: "力氣先留一點給自己。",
            focus: "自持",
            doList: [],
            dontList: [],
            categories: [],
            invitation: "",
            dayMasterLabelZh: "壬水",
            dayPillarLabel: "甲子",
            tenGodZh: "偏財"
        )
    }
}
