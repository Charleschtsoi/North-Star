import XCTest
@testable import NorthStar

/// NS-62 — Widgets: glanceable daily guidance (Home / Lock).
@MainActor
final class WidgetDailyTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        suiteName = "northstar.tests.widget.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
        if let suiteName {
            defaults?.removePersistentDomain(forName: suiteName)
        }
        defaults = nil
        suiteName = nil
    }

    // MARK: - AC: small + medium identity + one-liner

    func testPayloadCarriesIdentityAndOneLiner() {
        let store = WidgetDailyStore(defaults: defaults)
        let guidance = sampleGuidance()
        let payload = WidgetDailyPublisher.publish(
            guidance: guidance,
            identity: "壬水 · 紫微天府",
            isPremium: false,
            store: store
        )
        XCTAssertEqual(payload.identity, "壬水 · 紫微天府")
        XCTAssertEqual(payload.oneLiner, guidance.headline)
        XCTAssertFalse(payload.displayOneLiner.isEmpty)
        XCTAssertEqual(store.load()?.identity, "壬水 · 紫微天府")
    }

    func testYiJiHeadlineFallbackWhenOneLinerEmpty() {
        let payload = WidgetDailyPayload(
            calendarDay: "2026-10-09",
            identity: "壬水 · 紫微天府",
            oneLiner: "  ",
            yiJiHeadline: "今日可選 · 安靜待在一起",
            scoreCategories: [],
            isPremium: false,
            publishedAt: "2026-10-09T08:00:00Z"
        )
        XCTAssertEqual(payload.displayOneLiner, "今日可選 · 安靜待在一起")
    }

    func testWidgetFamiliesDocumentedInKind() {
        XCTAssertEqual(DailyGuidanceWidgetKind.id, "DailyGuidanceWidget")
        XCTAssertEqual(WidgetDailyCopy.brandZh, "北辰")
    }

    // MARK: - AC: deep link to Daily

    func testWidgetDeepLinkTargetsDailyTab() {
        let url = WidgetDeepLink.dailyURL
        XCTAssertEqual(AppTab.from(url: url), .daily)
        XCTAssertTrue(WidgetDeepLink.isWidgetSource(url))
        XCTAssertFalse(WidgetDeepLink.isWidgetSource(AppTab.daily.deepLinkURL))

        let navDefaults = UserDefaults(suiteName: "northstar.tests.widget.nav.\(UUID().uuidString)")!
        defer { navDefaults.removePersistentDomain(forName: navDefaults.suiteName!) }
        let store = AppNavigationStore(defaults: navDefaults)
        store.selectedTab = .charts
        XCTAssertTrue(store.open(url: url))
        XCTAssertEqual(store.selectedTab, .daily)
    }

    // MARK: - AC: once/day freshness + graceful stale

    func testFreshnessUsesLocalCalendarDay() {
        let day = WidgetDailyStore.calendarDay(for: Date(timeIntervalSince1970: 1_728_460_800)) // 2024-10-09 UTC-ish
        XCTAssertFalse(day.isEmpty)
        XCTAssertEqual(day.count, 10)

        let fresh = WidgetDailyPayload(
            calendarDay: WidgetDailyStore.calendarDay(for: .now),
            identity: "壬水 · 紫微天府",
            oneLiner: "先安頓自己。",
            yiJiHeadline: nil,
            scoreCategories: [],
            isPremium: false,
            publishedAt: "2026-10-09T08:00:00Z"
        )
        XCTAssertTrue(WidgetDailyStore.isFresh(fresh))

        let stale = WidgetDailyPayload(
            calendarDay: "1999-01-01",
            identity: "壬水 · 紫微天府",
            oneLiner: "昨日句子",
            yiJiHeadline: nil,
            scoreCategories: [],
            isPremium: false,
            publishedAt: "1999-01-01T08:00:00Z"
        )
        XCTAssertFalse(WidgetDailyStore.isFresh(stale))
        XCTAssertEqual(WidgetDailyCopy.staleTitleZh, "資料稍歇")
        XCTAssertFalse(WidgetDailyCopy.staleBodyZh.contains("兇"))
        XCTAssertFalse(WidgetDailyCopy.staleBodyZh.contains("大凶"))
    }

    // MARK: - AC: free/premium score categories

    func testFreeTierShowsOnlyCareerScore() {
        let all = sampleScores()
        let visible = WidgetScorePolicy.visibleCategories(from: all, isPremium: false)
        XCTAssertEqual(visible.map(\.id), ["career"])
        XCTAssertTrue(WidgetScorePolicy.showsScoreStrip(isPremium: false, categories: all))
    }

    func testPremiumTierShowsAllFourScores() {
        let all = sampleScores()
        let visible = WidgetScorePolicy.visibleCategories(from: all, isPremium: true)
        XCTAssertEqual(visible.map(\.id), ["career", "love", "energy", "mood"])
        XCTAssertEqual(WidgetScorePolicy.premiumVisibleIDs.count, 4)
    }

    func testPublishStoresPremiumFlag() {
        let store = WidgetDailyStore(defaults: defaults)
        let free = WidgetDailyPublisher.publish(
            guidance: sampleGuidance(),
            identity: "壬水 · 紫微天府",
            isPremium: false,
            store: store
        )
        XCTAssertFalse(free.isPremium)
        let premium = WidgetDailyPublisher.publish(
            guidance: sampleGuidance(),
            identity: "壬水 · 紫微天府",
            isPremium: true,
            store: store
        )
        XCTAssertTrue(premium.isPremium)
        XCTAssertEqual(
            WidgetScorePolicy.visibleCategories(from: premium.scoreCategories, isPremium: true).count,
            4
        )
    }

    // MARK: - AC: analytics widget_tap

    func testWidgetTapAnalyticsEvent() {
        XCTAssertEqual(WidgetDailyPublisher.analyticsEventName, "widget_tap")
        XCTAssertEqual(AnalyticsEvent.widgetTap.rawValue, "widget_tap")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.widgetTap))

        AnalyticsService.shared.trackWidgetTap(family: "systemSmall", isStale: false)
        XCTAssertEqual(memory.count(of: .widgetTap), 1)
        XCTAssertEqual(memory.events.first?.name, "widget_tap")
        XCTAssertEqual(memory.events.first?.properties["destination"], "daily")
        XCTAssertEqual(memory.events.first?.properties["source"], "widget")
    }

    // MARK: - Helpers

    private func sampleGuidance() -> DailyGuidance {
        DailyGuidance(
            headline: "今天先安頓自己，再靠近別人。",
            body: "壬水遇流日火氣，少急著辯贏。",
            focus: "安頓",
            doList: ["安靜待在一起"],
            dontList: ["硬拗"],
            categories: [
                .init(id: "career", title: "事業", score: 72, line: "短衝刺"),
                .init(id: "love", title: "感情", score: 68, line: "多聽完"),
                .init(id: "energy", title: "體力", score: 64, line: "早點歇"),
                .init(id: "mood", title: "心情", score: 70, line: "慢一點"),
            ],
            invitation: "收下今天這一句",
            dayMasterLabelZh: "壬水",
            dayPillarLabel: "甲子",
            tenGodZh: nil
        )
    }

    private func sampleScores() -> [WidgetScoreCategory] {
        [
            .init(id: "career", title: "事業", score: 72),
            .init(id: "love", title: "感情", score: 68),
            .init(id: "energy", title: "體力", score: 64),
            .init(id: "mood", title: "心情", score: 70),
        ]
    }
}
