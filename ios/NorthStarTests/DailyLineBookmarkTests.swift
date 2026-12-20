import XCTest
@testable import NorthStar

/// NS-145 — private 「這句留下」 bookmark of 「今日一句」 (same-day return).
@MainActor
final class DailyLineBookmarkTests: XCTestCase {

    private var defaults: UserDefaults!
    private var memory: MemoryAnalyticsClient!
    private let suiteName = "northstar.tests.dailyLineBookmark"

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

    // MARK: - AC: toggle stores bookmarkedDailyLine + day-key; clear; max one/day

    func testSetAndClearOneLinePerDay() {
        let day = "2026-12-20"
        let line = "今天先把力氣留給一件真正重要的事。"
        let stored = DailyLineBookmark.set(line, dayKey: day, defaults: defaults)
        XCTAssertEqual(stored?.line, line)
        XCTAssertEqual(stored?.dayKey, day)
        XCTAssertTrue(DailyLineBookmark.isBookmarked(today: day, defaults: defaults))
        XCTAssertEqual(DailyLineBookmark.keptLine(today: day, defaults: defaults), line)

        // Same-day overwrite keeps max one line.
        let second = "換一句也只留今天這句。"
        _ = DailyLineBookmark.set(second, dayKey: day, defaults: defaults)
        XCTAssertEqual(DailyLineBookmark.keptLine(today: day, defaults: defaults), second)

        DailyLineBookmark.clear(defaults: defaults)
        XCTAssertFalse(DailyLineBookmark.isBookmarked(today: day, defaults: defaults))
        XCTAssertNil(DailyLineBookmark.keptLine(today: day, defaults: defaults))
    }

    func testToggleAndNextDayClears() {
        let day = "2026-12-20"
        let line = "留下這句。"
        XCTAssertTrue(DailyLineBookmark.toggle(lead: line, dayKey: day, defaults: defaults))
        XCTAssertFalse(DailyLineBookmark.toggle(lead: line, dayKey: day, defaults: defaults))

        // Prior day leftover purged on next-day load.
        _ = DailyLineBookmark.set(line, dayKey: day, defaults: defaults)
        XCTAssertNil(DailyLineBookmark.load(today: "2026-12-21", defaults: defaults))
        XCTAssertFalse(DailyLineBookmark.isBookmarked(today: "2026-12-21", defaults: defaults))
    }

    // MARK: - AC: private local keys; never share / 合盤 surface names

    func testPersistenceKeysAndPrivacy() {
        XCTAssertEqual(
            DailyLineBookmark.lineKey,
            "northstar.dailyLineBookmark.bookmarkedDailyLine"
        )
        XCTAssertEqual(DailyLineBookmark.dayKeyKey, "northstar.dailyLineBookmark.dayKey")
        let model = try! String(
            contentsOf: URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("NorthStar/Models/DailyLineBookmark.swift"),
            encoding: .utf8
        )
        XCTAssertFalse(model.contains("UNMutableNotificationContent"))
        XCTAssertFalse(model.contains("ShareLink"))
        XCTAssertFalse(model.contains("Hepan"))
        XCTAssertFalse(model.contains("合盤"))
    }

    // MARK: - AC: glance reshown once; evening dismissible ≠ seed

    func testGlanceReshownOnceAndEveningDismiss() {
        let day = "2026-12-20"
        let line = "再看一眼就好。"
        _ = DailyLineBookmark.set(line, dayKey: day, defaults: defaults)
        XCTAssertTrue(DailyLineBookmark.shouldReshowOnGlance(today: day, defaults: defaults))
        DailyLineBookmark.markReshown(today: day, defaults: defaults)
        XCTAssertFalse(DailyLineBookmark.shouldReshowOnGlance(today: day, defaults: defaults))
        // Bookmark itself still present after reshown latch.
        XCTAssertEqual(DailyLineBookmark.keptLine(today: day, defaults: defaults), line)

        XCTAssertEqual(
            DailyLineBookmark.eveningContextLine(today: day, defaults: defaults),
            line
        )
        DailyLineBookmark.dismissEveningContext(today: day, defaults: defaults)
        XCTAssertNil(DailyLineBookmark.eveningContextLine(today: day, defaults: defaults))
        // Dismiss evening context does not clear the bookmark.
        XCTAssertEqual(DailyLineBookmark.keptLine(today: day, defaults: defaults), line)
    }

    // MARK: - AC: labels 繁中; ban FOMO / streak / XP

    func testCopyLabelsAndBannedFragments() {
        XCTAssertEqual(DailyLineBookmark.Copy.keepZh, "這句留下")
        XCTAssertEqual(DailyLineBookmark.Copy.keptZh, "已留下")
        XCTAssertEqual(DailyLineBookmark.keepLabel(language: .zhHant), "這句留下")
        XCTAssertEqual(DailyLineBookmark.keptLabel(language: .zhHant), "已留下")
        XCTAssertEqual(DailyLineBookmark.glanceLabel(language: .zhHant), "你留下的一句")

        let copyBlock = """
        \(DailyLineBookmark.Copy.keepZh)
        \(DailyLineBookmark.Copy.keptZh)
        \(DailyLineBookmark.Copy.glanceLabelZh)
        \(DailyLineBookmark.Copy.eveningLabelZh)
        \(DailyLineBookmark.Copy.eveningDismissZh)
        """
        for fragment in [
            "你沒留下昨天",
            "streak",
            "XP",
            "斷簽",
            "reopen your line",
        ] {
            XCTAssertTrue(DailyLineBookmark.bannedCopyFragments.contains(fragment))
            XCTAssertFalse(copyBlock.localizedCaseInsensitiveContains(fragment))
        }
    }

    // MARK: - AC: analytics outside coreFunnel; length bucket only

    func testAnalyticsHelpersLengthBucketOnly() {
        AnalyticsService.shared.trackDailyLineBookmarkSet(
            line: "今天先慢一點。",
            dayKey: "2026-12-20"
        )
        AnalyticsService.shared.trackDailyLineBookmarkCleared(dayKey: "2026-12-20")
        AnalyticsService.shared.trackDailyLineBookmarkReshown(
            line: "今天先慢一點。",
            dayKey: "2026-12-20"
        )
        XCTAssertEqual(memory.count(of: .dailyLineBookmarkSet), 1)
        XCTAssertEqual(memory.count(of: .dailyLineBookmarkCleared), 1)
        XCTAssertEqual(memory.count(of: .dailyLineBookmarkReshown), 1)
        let setEvent = memory.events.first {
            $0.name == AnalyticsEvent.dailyLineBookmarkSet.rawValue
        }
        XCTAssertEqual(setEvent?.properties["length_bucket"], "1-20")
        XCTAssertEqual(setEvent?.properties["day_key"], "2026-12-20")
        XCTAssertNil(setEvent?.properties["text"])
        XCTAssertNil(setEvent?.properties["line"])
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyLineBookmarkSet))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyLineBookmarkCleared))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyLineBookmarkReshown))
    }

    // MARK: - AC: free tier — no SoftPaywall gate in control

    func testControlHasNoPaywallGate() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let control = try String(
            contentsOf: root.appendingPathComponent(
                "NorthStar/Views/DailyLineBookmarkControl.swift"
            ),
            encoding: .utf8
        )
        XCTAssertTrue(control.contains("這句留下") || control.contains("keepZh"))
        XCTAssertTrue(control.contains("已留下") || control.contains("keptZh"))
        XCTAssertFalse(control.contains("SoftPaywall"))
        XCTAssertFalse(control.contains("isPremium"))
        XCTAssertFalse(control.contains("ShareLink"))

        let daily = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("DailyLineBookmarkControl"))
        XCTAssertTrue(daily.contains("dailyLineBookmark.surface.hero"))
        XCTAssertTrue(daily.contains("keptDailyLine"))
        XCTAssertTrue(daily.contains("handleDailyLineBookmarkToggle"))
        // Soft-share bar must not consume the bookmark store.
        if let shareRange = daily.range(of: "DailySoftShareBar(") {
            let slice = String(daily[shareRange.lowerBound...].prefix(800))
            XCTAssertFalse(slice.contains("DailyLineBookmark"))
        }
    }
}
