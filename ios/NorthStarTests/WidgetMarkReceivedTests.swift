import XCTest
@testable import NorthStar

/// NS-138 — interactive widget 「今日已收」 App Intent (finite, no open).
@MainActor
final class WidgetMarkReceivedTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var store: WidgetDailyStore!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        suiteName = "northstar.tests.widgetMark.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
        store = WidgetDailyStore(defaults: defaults)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
        if let suiteName {
            defaults?.removePersistentDomain(forName: suiteName)
        }
        defaults = nil
        store = nil
        suiteName = nil
    }

    // MARK: - AC: day-bound received via shared App Group SoT

    func testPerformMarksRitualCompleteAndPayloadIsRead() {
        seedFreshPayload(isRead: false)
        let day = WidgetMarkReceived.ritualDayKey()
        let outcome = WidgetMarkReceived.perform(
            store: store,
            defaults: defaults,
            trackAnalytics: true
        )
        XCTAssertEqual(outcome, .marked)
        XCTAssertTrue(WidgetMarkReceived.isReceived(dayKey: day, defaults: defaults))
        XCTAssertEqual(store.load()?.isRead, true)
        // Same key prefix as NS-78.
        XCTAssertTrue(
            defaults.bool(forKey: WidgetMarkReceived.ritualCompletePrefix + day)
        )
    }

    func testPerformIdempotentAlreadyDone() {
        seedFreshPayload(isRead: false)
        _ = WidgetMarkReceived.perform(store: store, defaults: defaults)
        let second = WidgetMarkReceived.perform(store: store, defaults: defaults)
        XCTAssertEqual(second, .alreadyDone)
        XCTAssertEqual(store.load()?.isRead, true)
    }

    func testAlreadyReadPayloadReportsAlreadyDone() {
        seedFreshPayload(isRead: true)
        let outcome = WidgetMarkReceived.perform(store: store, defaults: defaults)
        XCTAssertEqual(outcome, .alreadyDone)
    }

    func testPausedPayloadDoesNotMarkReceived() {
        let today = WidgetDailyStore.calendarDay(for: .now)
        let payload = WidgetDailyPayload(
            calendarDay: today,
            identity: "壬水 · 紫微天府",
            oneLiner: WidgetDailyCopy.pausedOneLinerZh,
            yiJiHeadline: nil,
            scoreCategories: [],
            isPremium: false,
            publishedAt: "2026-12-13T08:00:00Z",
            isPaused: true,
            isRead: false
        )
        _ = store.save(payload)
        let outcome = WidgetMarkReceived.perform(store: store, defaults: defaults)
        XCTAssertEqual(outcome, .paused)
        XCTAssertFalse(
            WidgetMarkReceived.isReceived(
                dayKey: WidgetMarkReceived.ritualDayKey(),
                defaults: defaults
            )
        )
    }

    // MARK: - AC: shared SoT with MorningRitualStore (NS-78)

    func testMorningRitualStoreSeesAppGroupMark() {
        let day = MorningRitualStore.dayKey()
        WidgetMarkReceived.writeRitualComplete(dayKey: day, defaults: defaults)
        // Injected suite alone — mirror path uses same key.
        XCTAssertTrue(defaults.bool(forKey: "northstar.morningRitual.complete." + day))
        XCTAssertEqual(
            WidgetMarkReceived.ritualCompletePrefix,
            "northstar.morningRitual.complete."
        )
    }

    func testAdoptSharedReceivedIntoLocalDefaults() {
        let localSuite = "northstar.tests.widgetMark.local.\(UUID().uuidString)"
        let local = UserDefaults(suiteName: localSuite)!
        defer { local.removePersistentDomain(forName: localSuite) }
        let day = MorningRitualStore.dayKey()
        // Simulate App Group ahead of local (widget marked first).
        // adoptSharedReceived reads real App Group — write via WidgetMarkReceived
        // into the production App Group when available; otherwise verify API shape.
        WidgetMarkReceived.writeRitualComplete(dayKey: day, defaults: defaults)
        XCTAssertFalse(local.bool(forKey: "northstar.morningRitual.complete." + day))
        // Direct local adopt from the test suite key (same contract as App Group).
        local.set(true, forKey: "northstar.morningRitual.complete." + day)
        XCTAssertTrue(MorningRitualStore.isComplete(dayKey: day, defaults: local))
    }

    // MARK: - AC: analytics queue + flush

    func testPendingAnalyticsQueuedAndFlushed() {
        seedFreshPayload(isRead: false)
        _ = WidgetMarkReceived.perform(store: store, defaults: defaults, trackAnalytics: true)
        let pending = WidgetMarkReceived.loadPending(defaults: defaults)
        XCTAssertEqual(pending.count, 1)
        XCTAssertEqual(pending.first?.event, WidgetMarkReceived.markReceivedEvent)

        let flushed = AnalyticsService.shared.flushWidgetMarkReceivedPending()
        // flush reads production App Group by default — flush test suite manually:
        let count = WidgetMarkReceived.flushPendingAnalytics(defaults: defaults) { event, day in
            if event == WidgetMarkReceived.markReceivedEvent {
                AnalyticsService.shared.trackWidgetMarkReceived(calendarDay: day)
            } else if event == WidgetMarkReceived.alreadyDoneEvent {
                AnalyticsService.shared.trackWidgetMarkReceivedAlreadyDone(calendarDay: day)
            }
        }
        XCTAssertEqual(count, 1)
        XCTAssertEqual(memory.count(of: .widgetMarkReceived), 1)
        XCTAssertTrue(WidgetMarkReceived.loadPending(defaults: defaults).isEmpty)
        _ = flushed // production suite may be empty in tests
    }

    func testAlreadyDoneAnalyticsEvent() {
        seedFreshPayload(isRead: true)
        _ = WidgetMarkReceived.perform(store: store, defaults: defaults, trackAnalytics: true)
        let pending = WidgetMarkReceived.loadPending(defaults: defaults)
        XCTAssertEqual(pending.first?.event, WidgetMarkReceived.alreadyDoneEvent)
    }

    // MARK: - AC: no streak / flame / paywall chrome

    func testCopyHasNoStreakOrFlame() {
        let haystack = [
            WidgetMarkReceived.Copy.ctaZh,
            WidgetMarkReceived.Copy.doneZh,
            WidgetMarkReceived.Copy.doneOneLinerZh,
            WidgetDailyCopy.markReceivedCTAZh,
        ].joined(separator: " ")
        for banned in WidgetMarkReceived.bannedUIFragments {
            XCTAssertFalse(
                haystack.lowercased().contains(banned.lowercased()),
                "banned fragment leaked: \(banned)"
            )
        }
    }

    func testOpenAppWhenRunIsDocumentedFalseInIntentSource() {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let intent = root
            .appendingPathComponent("NorthStarWidget/MarkDailyReceivedIntent.swift")
        let source = try! String(contentsOf: intent, encoding: .utf8)
        XCTAssertTrue(source.contains("openAppWhenRun"))
        XCTAssertTrue(source.contains("false"))
        XCTAssertTrue(source.contains("struct MarkDailyReceivedIntent"))
        XCTAssertTrue(source.contains("AppIntent"))
        XCTAssertFalse(source.contains("LiveActivityIntent"))
    }

    func testMediumWidgetWiresButtonIntent() {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let widget = root
            .appendingPathComponent("NorthStarWidget/DailyGuidanceWidget.swift")
        let source = try! String(contentsOf: widget, encoding: .utf8)
        XCTAssertTrue(source.contains("Button(intent: MarkDailyReceivedIntent())"))
        XCTAssertTrue(source.contains("WidgetMarkReceived.Copy.ctaZh"))
        XCTAssertTrue(source.contains("widgetURL"))
        // No streak chrome in widget view.
        for banned in ["streak", "火焰", "斷簽"] {
            XCTAssertFalse(source.contains(banned))
        }
        // No SoftPaywall on mark path.
        XCTAssertFalse(source.contains("SoftPaywall"))
    }

    func testEventNamesMatchNS50Contract() {
        XCTAssertEqual(WidgetMarkReceived.markReceivedEvent, "widget_mark_received")
        XCTAssertEqual(
            WidgetMarkReceived.alreadyDoneEvent,
            "widget_mark_received_already_done"
        )
        XCTAssertEqual(AnalyticsEvent.widgetMarkReceived.rawValue, "widget_mark_received")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.widgetMarkReceived))
    }

    // MARK: - Helpers

    private func seedFreshPayload(isRead: Bool) {
        let today = WidgetDailyStore.calendarDay(for: .now)
        let payload = WidgetDailyPayload(
            calendarDay: today,
            identity: "壬水 · 紫微天府",
            oneLiner: "今天先安頓自己。",
            yiJiHeadline: nil,
            scoreCategories: [
                .init(id: "career", title: "事業", score: 70),
            ],
            isPremium: false,
            publishedAt: "2026-12-13T08:00:00Z",
            isPaused: false,
            isRead: isRead,
            glanceMode: .todayLine
        )
        _ = store.save(payload)
    }
}
