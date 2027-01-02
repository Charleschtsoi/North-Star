import XCTest
@testable import NorthStar

/// NS-158 — soft 「今日落實」 day-carry of one 「可選」.
@MainActor
final class DailyCarryTests: XCTestCase {

    private var defaults: UserDefaults!
    private var memory: MemoryAnalyticsClient!
    private let suiteName = "northstar.tests.dailyCarry"

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    // MARK: - AC: set one carry; overwrite same-day; clear 「先不帶」

    func testSetOverwriteAndClearOneCarryPerDay() {
        let day = "2027-01-02"
        let first = DailyAgencyOptionItem(
            id: "choose-0",
            column: .choose,
            phraseZh: "先寫下再說",
            whyLine: "日主需要一點出口。"
        )
        let second = DailyAgencyOptionItem(
            id: "choose-1",
            column: .choose,
            phraseZh: "先照顧節奏",
            whyLine: "流日偏慢。"
        )
        let stored = DailyCarry.set(item: first, dayKey: day, defaults: defaults)
        XCTAssertEqual(stored?.itemId, "choose-0")
        XCTAssertEqual(stored?.phraseZh, "先寫下再說")
        XCTAssertEqual(DailyCarry.carriedItemId(today: day, defaults: defaults), "choose-0")

        // Cap = 1 — selecting another 可選 replaces the prior pick.
        _ = DailyCarry.set(item: second, dayKey: day, defaults: defaults)
        XCTAssertEqual(DailyCarry.carriedItemId(today: day, defaults: defaults), "choose-1")
        XCTAssertEqual(DailyCarry.carriedPhrase(today: day, defaults: defaults), "先照顧節奏")

        DailyCarry.clear(defaults: defaults)
        XCTAssertFalse(DailyCarry.isSet(today: day, defaults: defaults))
        XCTAssertNil(DailyCarry.carriedPhrase(today: day, defaults: defaults))
    }

    // MARK: - AC: 緩一緩 never selectable; ease-* ids rejected

    func testEaseColumnNeverSelectableAsCarry() {
        let day = "2027-01-02"
        let ease = DailyAgencyOptionItem(
            id: "ease-0",
            column: .ease,
            phraseZh: "先別急著推進",
            whyLine: "緩一緩。"
        )
        XCTAssertNil(DailyCarry.set(item: ease, dayKey: day, defaults: defaults))
        XCTAssertNil(
            DailyCarry.set(
                itemId: "ease-0",
                phraseZh: "先別急著推進",
                dayKey: day,
                defaults: defaults
            )
        )
        XCTAssertFalse(DailyCarry.isSelectableCarryItemId("ease-0"))
        XCTAssertTrue(DailyCarry.isSelectableCarryItemId("choose-0"))
        XCTAssertNil(DailyCarry.load(today: day, defaults: defaults))
    }

    // MARK: - AC: midnight / day-key rollover clears carry

    func testDayKeyRolloverClearsCarry() {
        let day = "2027-01-02"
        _ = DailyCarry.set(
            itemId: "choose-0",
            phraseZh: "今天可以試試慢一點",
            dayKey: day,
            defaults: defaults
        )
        XCTAssertNil(DailyCarry.load(today: "2027-01-03", defaults: defaults))
        XCTAssertFalse(DailyCarry.isSet(today: "2027-01-03", defaults: defaults))
    }

    // MARK: - AC: glance once per day

    func testGlanceShownOncePerDay() {
        let day = "2027-01-02"
        _ = DailyCarry.set(
            itemId: "choose-0",
            phraseZh: "先照顧節奏",
            dayKey: day,
            defaults: defaults
        )
        XCTAssertTrue(DailyCarry.shouldShowGlance(today: day, defaults: defaults))
        DailyCarry.markGlanceShown(today: day, defaults: defaults)
        XCTAssertFalse(DailyCarry.shouldShowGlance(today: day, defaults: defaults))
        XCTAssertEqual(DailyCarry.carriedPhrase(today: day, defaults: defaults), "先照顧節奏")
    }

    // MARK: - AC: invitation copy; ban obligation / 打卡 / streak

    func testCopyLabelsAndBannedFragments() {
        XCTAssertEqual(DailyCarry.Copy.applyZh, "落實")
        XCTAssertEqual(DailyCarry.Copy.appliedZh, "今日落實")
        XCTAssertEqual(DailyCarry.Copy.clearZh, "先不帶")
        XCTAssertEqual(DailyCarry.Copy.inviteZh, "今天可以試試")
        XCTAssertEqual(DailyCarry.inviteLabel(language: .zhHant), "今天可以試試")
        XCTAssertEqual(DailyCarry.clearLabel(language: .zhHant), "先不帶")

        let copyBlock = """
        \(DailyCarry.Copy.applyZh)
        \(DailyCarry.Copy.appliedZh)
        \(DailyCarry.Copy.inviteZh)
        \(DailyCarry.Copy.clearZh)
        \(DailyCarry.Copy.glanceLabelZh)
        """
        for fragment in ["記得完成", "錯過宜事", "打卡", "streak", "XP"] {
            XCTAssertTrue(DailyCarry.bannedCopyFragments.contains(fragment))
            XCTAssertFalse(copyBlock.localizedCaseInsensitiveContains(fragment))
        }
    }

    // MARK: - AC: analytics outside coreFunnel; no completion streak metric

    func testAnalyticsHelpersNoPhraseOrStreak() {
        AnalyticsService.shared.trackDailyCarrySet(itemId: "choose-0", dayKey: "2027-01-02")
        AnalyticsService.shared.trackDailyCarryCleared(dayKey: "2027-01-02")
        AnalyticsService.shared.trackDailyCarryGlanceShown(
            itemId: "choose-0",
            dayKey: "2027-01-02"
        )
        XCTAssertEqual(memory.count(of: .dailyCarrySet), 1)
        XCTAssertEqual(memory.count(of: .dailyCarryCleared), 1)
        XCTAssertEqual(memory.count(of: .dailyCarryGlanceShown), 1)
        let setEvent = memory.events.first {
            $0.name == AnalyticsEvent.dailyCarrySet.rawValue
        }
        XCTAssertEqual(setEvent?.properties["item_id"], "choose-0")
        XCTAssertEqual(setEvent?.properties["day_key"], "2027-01-02")
        XCTAssertNil(setEvent?.properties["phrase"])
        XCTAssertNil(setEvent?.properties["text"])
        XCTAssertNil(setEvent?.properties["completion_rate"])
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyCarrySet))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyCarryCleared))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyCarryGlanceShown))
    }

    // MARK: - AC: free tier — no SoftPaywall on carry surfaces

    func testCarrySurfacesHaveNoPaywallGate() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let control = try String(
            contentsOf: root.appendingPathComponent(
                "NorthStar/Views/DailyCarryControl.swift"
            ),
            encoding: .utf8
        )
        XCTAssertTrue(control.contains("落實") || control.contains("applyZh"))
        XCTAssertTrue(control.contains("先不帶") || control.contains("clearZh"))
        XCTAssertFalse(control.contains("SoftPaywall"))
        XCTAssertFalse(control.contains("isPremium"))

        let agency = try String(
            contentsOf: root.appendingPathComponent(
                "NorthStar/Views/DailyAgencyOptionsView.swift"
            ),
            encoding: .utf8
        )
        XCTAssertTrue(agency.contains("DailyCarryChip"))
        XCTAssertTrue(agency.contains("allowsCarry"))
        XCTAssertFalse(agency.contains("SoftPaywall"))

        let daily = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("handleDailyCarrySet"))
        XCTAssertTrue(daily.contains("dailyCarry.surface.midDay"))
        XCTAssertTrue(daily.contains("sameDayGlance") || daily.contains("carriedPhrase"))
    }

    // MARK: - AC: hard-day path still allows gentle 可選 carry wiring

    func testHardDayOptionalMoveCanSetCarry() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let daily = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("onOptionalMoveTapped"))
        XCTAssertTrue(daily.contains("handleDailyCarrySet"))
        // Hard-day section still hosts yiJi below (agency 落實 available).
        XCTAssertTrue(daily.contains("hardDaySection"))
        XCTAssertTrue(daily.contains("yiJi(guidance)"))
    }
}
