import XCTest
@testable import NorthStar

/// NS-89 — Daily 宜忌 as 「今日可選 / 今日緩一緩」 agency options.
@MainActor
final class DailyAgencyOptionTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    // MARK: - AC: agency column titles (no 大吉/大凶)

    func testColumnTitlesAreAgencyNotDoom() {
        XCTAssertEqual(DailyAgencyOptionCopyBank.chooseColumnTitleZh, "今日可選")
        XCTAssertEqual(DailyAgencyOptionCopyBank.easeColumnTitleZh, "今日緩一緩")
        XCTAssertEqual(DailyAgencyColumn.choose.titleZh, "今日可選")
        XCTAssertEqual(DailyAgencyColumn.ease.titleZh, "今日緩一緩")
        for column in DailyAgencyColumn.allCases {
            XCTAssertFalse(column.titleZh.contains("大吉"))
            XCTAssertFalse(column.titleZh.contains("大凶"))
            XCTAssertFalse(column.titleZh.contains("宜"))
            XCTAssertFalse(column.titleZh == "忌")
        }
    }

    // MARK: - AC: hard cap max 2 per column; empty allowed

    func testHardCapMaxTwoPerColumn() {
        let guidance = sampleGuidance(
            doList: ["甲", "乙", "丙", "丁"],
            dontList: ["戊", "己", "庚"]
        )
        let pair = DailyAgencyOptionMapper.items(from: guidance)
        XCTAssertEqual(pair.choose.count, 2)
        XCTAssertEqual(pair.choose.map(\.phraseZh), ["甲", "乙"])
        XCTAssertEqual(pair.ease.count, 2)
        XCTAssertEqual(pair.ease.map(\.phraseZh), ["戊", "己"])
        XCTAssertEqual(DailyAgencyOptionCopyBank.maxItemsPerColumn, 2)
    }

    func testEmptyColumnAllowed() {
        let guidance = sampleGuidance(doList: ["先寫下再說"], dontList: [])
        let pair = DailyAgencyOptionMapper.items(from: guidance)
        XCTAssertEqual(pair.choose.count, 1)
        XCTAssertTrue(pair.ease.isEmpty)
    }

    // MARK: - AC: short verb phrases + why from NS-73

    func testWhyLineUsesDayMasterTimesLiuri() {
        let guidance = sampleGuidance()
        let why = DailyAgencyOptionMapper.whyLine(from: guidance)
        XCTAssertTrue(why.contains("壬水"))
        XCTAssertTrue(why.contains("流日"))
        XCTAssertFalse(DailyAgencyOptionMapper.containsBannedFragment(why))
    }

    func testItemsCarryWhyLine() {
        let guidance = sampleGuidance()
        let items = DailyAgencyOptionMapper.allItems(from: guidance)
        XCTAssertFalse(items.isEmpty)
        for item in items {
            XCTAssertFalse(item.whyLine.isEmpty)
            XCTAssertFalse(item.phraseZh.isEmpty)
        }
    }

    // MARK: - AC: ban list

    func testBannedFragmentsCoverFearMedicalFinanceUltimatum() {
        let banned = DailyAgencyOptionMapper.bannedFragments
        for fragment in ["大吉", "大凶", "保證獲利", "治病", "會死", "再不看會", "分手最後通牒"] {
            XCTAssertTrue(banned.contains(fragment), "missing ban: \(fragment)")
        }
        let cleaned = DailyAgencyOptionMapper.sanitize("今日大凶宜緩")
        XCTAssertFalse(cleaned.contains("大凶"))
        XCTAssertFalse(DailyAgencyOptionMapper.containsBannedFragment("先寫下再說"))
    }

    // MARK: - AC: free tier both columns; unified list

    func testFreeTierExposesBothColumnsWithoutPaywallFlag() {
        let guidance = sampleGuidance()
        let pair = DailyAgencyOptionMapper.items(from: guidance)
        XCTAssertFalse(pair.choose.isEmpty)
        XCTAssertFalse(pair.ease.isEmpty)
        // Mapper has no isPremium / isReadable gate — both columns always built.
        let source = try! String(
            contentsOf: repoRoot()
                .appendingPathComponent("ios/NorthStar/Models/DailyAgencyOption.swift"),
            encoding: .utf8
        )
        XCTAssertFalse(source.contains("isPremium"))
        XCTAssertFalse(source.contains("paywall"))
    }

    func testUnifiedAgencyListNotDualWalls() {
        let source = try! String(
            contentsOf: repoRoot()
                .appendingPathComponent("ios/NorthStar/Views/DailyAgencyOptionsView.swift"),
            encoding: .utf8
        )
        XCTAssertFalse(source.contains("八字宜忌"))
        XCTAssertFalse(source.contains("紫微宜忌"))
        XCTAssertTrue(source.contains("今日可選"))
        XCTAssertTrue(source.contains("今日緩一緩"))
    }

    // MARK: - AC: no failed UI; independent of 今日已讀

    func testAgencyViewHasNoCheckboxOrFailedChrome() {
        let viewSource = try! String(
            contentsOf: repoRoot()
                .appendingPathComponent("ios/NorthStar/Views/DailyAgencyOptionsView.swift"),
            encoding: .utf8
        )
        XCTAssertFalse(viewSource.contains("Toggle("))
        XCTAssertFalse(viewSource.contains("Checkbox"))
        XCTAssertFalse(viewSource.contains("失敗"))
        XCTAssertFalse(viewSource.contains("打勾"))
        XCTAssertFalse(viewSource.contains("northStarCinnabar"))

        let daily = try! String(
            contentsOf: repoRoot()
                .appendingPathComponent("ios/NorthStar/Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("DailyAgencyOptionsView"))
        XCTAssertTrue(daily.contains("morningRitualCompleteSection"))
        // Agency block must not call MorningRitualStore.
        let yiJiSlice = daily.components(separatedBy: "private func yiJi").last ?? ""
        let yiJiBody = yiJiSlice.components(separatedBy: "private func shareSection").first ?? ""
        XCTAssertFalse(yiJiBody.contains("MorningRitualStore"))
        XCTAssertFalse(yiJiBody.contains("DailyCheckInStore"))
    }

    // MARK: - Analytics outside core funnel

    func testAnalyticsDailyAgencyTapOutsideCoreFunnel() {
        AnalyticsService.shared.trackDailyAgencyTap(column: "choose", itemId: "choose-0")
        XCTAssertEqual(memory.count(of: .dailyAgencyTap), 1)
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyAgencyTap))
    }

    // MARK: - Widget crumb

    func testWidgetHeadlineUsesChooseFraming() {
        let guidance = sampleGuidance(doList: ["安靜待在一起"], dontList: ["少開多線對話"])
        let headline = DailyAgencyOptionMapper.widgetHeadline(from: guidance)
        XCTAssertEqual(headline, "今日可選 · 安靜待在一起")
    }

    // MARK: - Helpers

    private func sampleGuidance(
        doList: [String] = ["先寫下再說", "找一個人一起做完小事"],
        dontList: [String] = ["少開多線對話", "為合群超額答應"]
    ) -> DailyGuidance {
        DailyGuidance(
            headline: "先寫下來，再決定要不要公開",
            body: "你是壬水。流日甲子遇食神，創作欲會比較旺。草稿可以奔放，發送鍵請慢一點。",
            focus: "草稿",
            doList: doList,
            dontList: dontList,
            categories: [
                .init(id: "career", title: "事業", score: 70, line: "讓作品自己說話。"),
                .init(id: "love", title: "感情", score: 60, line: "把感覺說清楚就好。"),
                .init(id: "energy", title: "體力", score: 55, line: "螢幕時間設個上限。"),
                .init(id: "mood", title: "心情", score: 65, line: "靈感很多。挑一個就夠。"),
            ],
            invitation: "你，今天是壬水遇流日甲子。",
            dayMasterLabelZh: "壬水",
            dayPillarLabel: "甲子",
            tenGodZh: "食神"
        )
    }

    private func repoRoot() -> URL {
        var url = URL(fileURLWithPath: #filePath)
        while url.lastPathComponent != "ios" && url.pathComponents.count > 1 {
            url.deleteLastPathComponent()
        }
        url.deleteLastPathComponent()
        return url
    }
}
