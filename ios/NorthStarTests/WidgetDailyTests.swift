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
        XCTAssertEqual(WidgetDailyCopy.staleTitleZh, WidgetDailyCopy.waitingTitleZh)
        XCTAssertEqual(WidgetDailyCopy.waitingTitleZh, "今日指引準備中")
        XCTAssertFalse(WidgetDailyCopy.staleBodyZh.contains("兇"))
        XCTAssertFalse(WidgetDailyCopy.staleBodyZh.contains("大凶"))
    }

    // MARK: - NS-110 day-bound bridge

    func testBridgeIgnoresYesterdayGuidanceForTodayFace() {
        let yesterday = WidgetDailyPayload(
            calendarDay: "1999-01-01",
            identity: "壬水 · 紫微天府",
            oneLiner: "昨日不該再出現的句子",
            yiJiHeadline: nil,
            scoreCategories: [],
            isPremium: false,
            publishedAt: "1999-01-01T08:00:00Z"
        )
        let face = WidgetDailyBridge.resolveFace(payload: yesterday, on: .now)
        XCTAssertEqual(face.kind, .waiting)
        XCTAssertEqual(face.identity, "壬水 · 紫微天府")
        XCTAssertFalse(face.oneLiner.contains("昨日"))
        XCTAssertEqual(face.oneLiner, WidgetDailyCopy.waitingBodyZh)
        XCTAssertNil(face.payload)
    }

    func testBridgeFreshAndReadCompleteFaces() {
        let today = WidgetDailyStore.calendarDay(for: .now)
        let fresh = WidgetDailyPayload(
            calendarDay: today,
            identity: "壬水 · 紫微天府",
            oneLiner: "今天先安頓自己。",
            yiJiHeadline: nil,
            scoreCategories: [],
            isPremium: false,
            publishedAt: "2026-11-15T08:00:00Z",
            isRead: false,
            glanceMode: .todayLine
        )
        XCTAssertEqual(WidgetDailyBridge.resolveFace(payload: fresh).kind, .fresh)

        // NS-125 — 「已收到」優先 mode surfaces the calm finished face when isRead.
        let read = WidgetDailyPayload(
            calendarDay: today,
            identity: "壬水 · 紫微天府",
            oneLiner: "今天先安頓自己。",
            yiJiHeadline: nil,
            scoreCategories: [],
            isPremium: false,
            publishedAt: "2026-11-15T08:00:00Z",
            isRead: true,
            glanceMode: .readPrefer
        )
        let readFace = WidgetDailyBridge.resolveFace(payload: read, glanceMode: .readPrefer)
        XCTAssertEqual(readFace.kind, .readComplete)
        XCTAssertEqual(readFace.oneLiner, WidgetDailyCopy.readCompleteOneLinerZh)
    }

    func testBridgePausedFaceNoGuilt() {
        let today = WidgetDailyStore.calendarDay(for: .now)
        let paused = WidgetDailyPayload(
            calendarDay: today,
            identity: "壬水 · 紫微天府",
            oneLiner: WidgetDailyCopy.pausedOneLinerZh,
            yiJiHeadline: nil,
            scoreCategories: [],
            isPremium: false,
            publishedAt: "2026-11-15T08:00:00Z",
            isPaused: true
        )
        let face = WidgetDailyBridge.resolveFace(payload: paused)
        XCTAssertEqual(face.kind, .paused)
        XCTAssertFalse(face.oneLiner.contains("大凶"))
        XCTAssertFalse(face.oneLiner.lowercased().contains("streak"))
        XCTAssertFalse(face.oneLiner.contains("錯過"))
    }

    func testTimelineIncludesMidnightEntry() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let noon = cal.date(from: DateComponents(year: 2026, month: 11, day: 15, hour: 12))!
        let dates = WidgetDailyBridge.timelineDates(from: noon, calendar: cal)
        XCTAssertEqual(dates.count, 2)
        XCTAssertEqual(dates[0], noon)
        let midnight = WidgetDailyBridge.nextMidnight(after: noon, calendar: cal)
        XCTAssertEqual(dates[1], midnight)
        XCTAssertEqual(cal.component(.hour, from: midnight), 0)
        XCTAssertEqual(cal.component(.day, from: midnight), 16)
    }

    func testDeepLinkIncludesCalendarDay() {
        let url = WidgetDeepLink.dailyURL(calendarDay: "2026-11-15")
        XCTAssertEqual(AppTab.from(url: url), .daily)
        XCTAssertTrue(WidgetDeepLink.isWidgetSource(url))
        XCTAssertEqual(WidgetDeepLink.calendarDay(from: url), "2026-11-15")

        let navDefaults = UserDefaults(suiteName: "northstar.tests.widget.day.\(UUID().uuidString)")!
        defer { navDefaults.removePersistentDomain(forName: navDefaults.suiteName!) }
        let nav = AppNavigationStore(defaults: navDefaults)
        nav.selectedTab = .charts
        XCTAssertTrue(nav.open(url: url))
        XCTAssertEqual(nav.selectedTab, .daily)
        XCTAssertEqual(nav.consumePendingDailyDay(), "2026-11-15")
        XCTAssertNil(nav.pendingDailyDay)
    }

    func testMarkReadFlipsFlagAndPublishTracksFreshness() {
        let store = WidgetDailyStore(defaults: defaults)
        let payload = WidgetDailyPublisher.publish(
            guidance: sampleGuidance(),
            identity: "壬水 · 紫微天府",
            isPremium: false,
            store: store,
            isRead: false
        )
        XCTAssertFalse(payload.isRead)
        XCTAssertEqual(memory.count(of: .widgetFreshnessOk), 1)

        let marked = WidgetDailyPublisher.markRead(store: store)
        XCTAssertEqual(marked?.isRead, true)
        XCTAssertEqual(store.load()?.isRead, true)
    }

    func testWidgetFreshnessAnalyticsOutsideCoreFunnel() {
        XCTAssertEqual(WidgetDailyBridge.freshnessOkEvent, "widget_freshness_ok")
        XCTAssertEqual(WidgetDailyBridge.staleWaitingEvent, "widget_stale_waiting")
        XCTAssertEqual(WidgetDailyBridge.deeplinkMissEvent, "widget_deeplink_miss")
        XCTAssertEqual(AnalyticsEvent.widgetFreshnessOk.rawValue, "widget_freshness_ok")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.widgetFreshnessOk))

        AnalyticsService.shared.trackWidgetStaleWaiting(calendarDay: "2026-11-15")
        AnalyticsService.shared.trackWidgetDeeplinkMiss(reason: "unresolved_url")
        XCTAssertEqual(memory.count(of: .widgetStaleWaiting), 1)
        XCTAssertEqual(memory.count(of: .widgetDeeplinkMiss), 1)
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
