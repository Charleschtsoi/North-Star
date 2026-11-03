import XCTest
@testable import NorthStar

/// NS-98 — same-day re-open 「已收到」 calm glance after morning ritual complete.
@MainActor
final class SameDayReopenGlanceTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        suiteName = "northstar.tests.sameDayGlance.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        memory = nil
    }

    // MARK: - AC: present only when ritual complete; not when expanded / forced section

    func testGlanceHiddenWhenRitualIncomplete() {
        XCTAssertFalse(
            SameDayReopenGlance.shouldPresent(
                ritualComplete: false,
                userExpanded: false,
                forcedSectionDeepLink: false
            )
        )
    }

    func testGlanceShownWhenCompleteAndCollapsed() {
        XCTAssertTrue(
            SameDayReopenGlance.shouldPresent(
                ritualComplete: true,
                userExpanded: false,
                forcedSectionDeepLink: false
            )
        )
    }

    func testGlanceHiddenAfterExpand() {
        XCTAssertFalse(
            SameDayReopenGlance.shouldPresent(
                ritualComplete: true,
                userExpanded: true,
                forcedSectionDeepLink: false
            )
        )
    }

    func testGlanceHiddenWhenSectionDeepLinkForced() {
        XCTAssertFalse(
            SameDayReopenGlance.shouldPresent(
                ritualComplete: true,
                userExpanded: false,
                forcedSectionDeepLink: true
            )
        )
    }

    // MARK: - AC: midnight / day-key clears via NS-78

    func testDayKeyAlignsWithMorningRitualStore() {
        let calendar = Calendar(identifier: .gregorian)
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 11
        comps.day = 3
        let day = calendar.date(from: comps)!
        XCTAssertEqual(
            SameDayReopenGlance.dayKey(for: day, calendar: calendar),
            MorningRitualStore.dayKey(for: day, calendar: calendar)
        )
        XCTAssertEqual(
            SameDayReopenGlance.dayKey(for: day, calendar: calendar),
            "2026-11-03"
        )
    }

    func testCompleteFlagIsDayScoped() {
        let calendar = Calendar(identifier: .gregorian)
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 11
        comps.day = 3
        let day1 = calendar.date(from: comps)!
        let day2 = calendar.date(byAdding: .day, value: 1, to: day1)!
        let ok = MorningRitualCompleteCondition(
            identityVisible: true,
            primaryInsightSeen: true,
            usedCheckIn: false,
            usedExplicitDone: true
        )
        XCTAssertTrue(
            MorningRitualStore.markComplete(
                condition: ok,
                on: day1,
                calendar: calendar,
                defaults: defaults
            )
        )
        XCTAssertTrue(
            MorningRitualStore.isComplete(on: day1, calendar: calendar, defaults: defaults)
        )
        XCTAssertFalse(
            MorningRitualStore.isComplete(on: day2, calendar: calendar, defaults: defaults)
        )
        // Next local day → unread path (no glance).
        XCTAssertFalse(
            SameDayReopenGlance.shouldPresent(
                ritualComplete: MorningRitualStore.isComplete(
                    on: day2,
                    calendar: calendar,
                    defaults: defaults
                ),
                userExpanded: false,
                forcedSectionDeepLink: false
            )
        )
    }

    // MARK: - AC: offline cached takeaway

    func testOfflineTakeawayCacheRoundTrip() {
        let key = "2026-11-03"
        SameDayReopenGlance.cacheTakeaway("先安住自己，再談說服。", dayKey: key, defaults: defaults)
        XCTAssertEqual(
            SameDayReopenGlance.cachedTakeaway(dayKey: key, defaults: defaults),
            "先安住自己，再談說服。"
        )
        let resolved = SameDayReopenGlance.resolveTakeaway(
            liveHeadline: "",
            dayKey: key,
            defaults: defaults
        )
        XCTAssertEqual(resolved, "先安住自己，再談說服。")
    }

    func testLiveHeadlinePreferredAndCached() {
        let key = "2026-11-03"
        SameDayReopenGlance.cacheTakeaway("舊句", dayKey: key, defaults: defaults)
        let resolved = SameDayReopenGlance.resolveTakeaway(
            liveHeadline: "今日主線",
            dayKey: key,
            defaults: defaults
        )
        XCTAssertEqual(resolved, "今日主線")
        XCTAssertEqual(
            SameDayReopenGlance.cachedTakeaway(dayKey: key, defaults: defaults),
            "今日主線"
        )
    }

    // MARK: - AC: copy + bans

    func testCopyCompositionBilingualAndCalm() {
        let zh = SameDayReopenGlanceCopy.resolve(language: .zhHant)
        XCTAssertEqual(zh.soft, "今日指引已收到。需要時再展開。")
        XCTAssertEqual(zh.expandCTA, "展開今日")
        XCTAssertEqual(zh.title, "已收到")

        let en = SameDayReopenGlanceCopy.resolve(language: .en)
        XCTAssertTrue(en.soft.contains("guidance is with you"))
        XCTAssertEqual(en.expandCTA, "Expand today")

        for banned in SameDayReopenGlance.bannedUIFragments {
            XCTAssertFalse(zh.soft.lowercased().contains(banned.lowercased()))
            XCTAssertFalse(zh.expandCTA.lowercased().contains(banned.lowercased()))
            XCTAssertFalse(en.soft.lowercased().contains(banned.lowercased()))
        }
    }

    // MARK: - AC: deep-link section parsing

    func testDailySectionDeepLinkParsedAndConsumed() {
        let nav = AppNavigationStore(defaults: defaults)
        let url = URL(string: "northstar://tab/daily?section=lesson")!
        XCTAssertEqual(AppNavigationStore.dailySection(from: url), "lesson")
        XCTAssertTrue(nav.open(url: url))
        XCTAssertEqual(nav.selectedTab, .daily)
        XCTAssertEqual(nav.pendingDailySection, "lesson")
        XCTAssertEqual(nav.consumePendingDailySection(), "lesson")
        XCTAssertNil(nav.pendingDailySection)
    }

    func testWidgetDeepLinkWithoutSectionDoesNotForce() {
        let url = URL(string: "northstar://tab/daily?from=widget")!
        XCTAssertNil(AppNavigationStore.dailySection(from: url))
    }

    // MARK: - AC: analytics outside coreFunnel

    func testAnalyticsEventNameAndTrack() {
        XCTAssertEqual(SameDayReopenGlance.analyticsEventName, "same_day_reopen_glance")
        XCTAssertEqual(AnalyticsEvent.sameDayReopenGlance.rawValue, "same_day_reopen_glance")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.sameDayReopenGlance))

        AnalyticsService.shared.trackSameDayReopenGlance(expanded: false)
        AnalyticsService.shared.trackSameDayReopenGlance(expanded: true)
        XCTAssertEqual(memory.count(of: .sameDayReopenGlance), 2)
        let props = memory.events.filter { $0.name == AnalyticsEvent.sameDayReopenGlance.rawValue }
            .map(\.properties)
        XCTAssertEqual(props.first?["expanded"], "false")
        XCTAssertEqual(props.last?["expanded"], "true")
    }

    // MARK: - Source contracts

    func testDailyHomeWiresSameDayGlance() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/DailyHomeView.swift")
        let daily = try String(contentsOf: root, encoding: .utf8)
        XCTAssertTrue(daily.contains("SameDayReopenGlanceView"))
        XCTAssertTrue(daily.contains("prefersSameDayGlance"))
        XCTAssertTrue(daily.contains("applySameDayReopenRouting"))
        XCTAssertTrue(daily.contains("expandSameDayGlance"))
        XCTAssertTrue(daily.contains("collapseSameDayGlance"))
        XCTAssertTrue(daily.contains("trackSameDayReopenGlance"))
        XCTAssertTrue(daily.contains("consumePendingDailySection"))
        // Glance path must not introduce paywall / streak chrome.
        let glanceIdx = daily.range(of: "sameDayGlanceContent")!.lowerBound
        let glanceSlice = String(daily[glanceIdx...].prefix(1200))
        XCTAssertFalse(glanceSlice.contains("SoftPaywall"))
        XCTAssertFalse(glanceSlice.lowercased().contains("streak"))
    }

    func testGlanceViewCompositionIdentifiers() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/SameDayReopenGlanceView.swift")
        let view = try String(contentsOf: root, encoding: .utf8)
        XCTAssertTrue(view.contains("sameDayGlance.identity"))
        XCTAssertTrue(view.contains("sameDayGlance.takeaway"))
        XCTAssertTrue(view.contains("sameDayGlance.soft"))
        XCTAssertTrue(view.contains("sameDayGlance.expandCTA"))
        XCTAssertTrue(view.contains("InkWashBackground") == false) // parent ZStack owns ink
        XCTAssertFalse(view.lowercased().contains("streak"))
        XCTAssertFalse(view.contains("SoftPaywall"))
    }
}
