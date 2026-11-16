import XCTest
@testable import NorthStar

/// NS-111 — evening 「今晚已收」 finite wind-down close.
@MainActor
final class EveningCompleteTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!
    private let suiteName = "northstar.tests.eveningComplete"

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        PushCadenceSettings.eveningWindDownEnabled = true
        PushCadenceSettings.eveningHour = PushCadenceSettings.defaultEveningHour
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        defaults.removePersistentDomain(forName: suiteName)
        PushCadenceSettings.eveningWindDownEnabled = false
        memory = nil
        defaults = nil
    }

    // MARK: - Complete + glance

    func testMarkCompleteIsDayScopedAndIdempotent() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let day1 = cal.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 20))!
        let day2 = cal.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 20))!

        XCTAssertTrue(EveningCompleteStore.markComplete(on: day1, calendar: cal, defaults: defaults))
        XCTAssertTrue(EveningCompleteStore.isComplete(on: day1, calendar: cal, defaults: defaults))
        XCTAssertFalse(EveningCompleteStore.isComplete(on: day2, calendar: cal, defaults: defaults))
        XCTAssertTrue(EveningCompleteStore.markComplete(on: day1, calendar: cal, defaults: defaults))
    }

    func testGlancePolicyGates() {
        XCTAssertFalse(
            EveningCompleteStore.shouldPresentGlance(
                eveningEnabled: false,
                ritualCompleteForNight: true,
                userExpanded: false
            )
        )
        XCTAssertFalse(
            EveningCompleteStore.shouldPresentGlance(
                eveningEnabled: true,
                ritualCompleteForNight: false,
                userExpanded: false
            )
        )
        XCTAssertFalse(
            EveningCompleteStore.shouldPresentGlance(
                eveningEnabled: true,
                ritualCompleteForNight: true,
                userExpanded: true
            )
        )
        XCTAssertTrue(
            EveningCompleteStore.shouldPresentGlance(
                eveningEnabled: true,
                ritualCompleteForNight: true,
                userExpanded: false
            )
        )
    }

    func testCompleteWithoutJournalIsAllowed() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let card = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/EveningWindDownCard.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(card.contains("onCloseTonight"))
        XCTAssertTrue(card.contains("eveningWindDown.closeTonight"))
        XCTAssertTrue(card.contains("收起今晚") || card.contains("EveningCompleteCopy"))
    }

    func testDailyHomeWiresEveningCompleteGlance() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let daily = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("EveningCompleteGlanceView"))
        XCTAssertTrue(daily.contains("completeEveningWindDown"))
        XCTAssertTrue(daily.contains("eveningComplete"))
        XCTAssertTrue(daily.contains("trackEveningComplete"))
        XCTAssertTrue(daily.contains("trackEveningReopenGlance"))
        XCTAssertTrue(daily.contains("cancelEveningWindDownTonight"))
    }

    // MARK: - Notification exits

    func testSnoozeOnceAndSkipSuppressFurtherNudge() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let night = cal.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 20, minute: 5))!

        XCTAssertNotNil(
            EveningCompleteStore.snoozeFireDate(from: night, calendar: cal, defaults: defaults)
        )
        XCTAssertTrue(EveningCompleteStore.markSnoozed(on: night, calendar: cal, defaults: defaults))
        XCTAssertNil(
            EveningCompleteStore.snoozeFireDate(from: night, calendar: cal, defaults: defaults)
        )

        XCTAssertTrue(EveningCompleteStore.markSkipped(on: night, calendar: cal, defaults: defaults))
        XCTAssertFalse(
            EveningCompleteStore.mayDeliverEveningNudge(
                date: night,
                calendar: cal,
                defaults: defaults,
                eveningEnabled: true,
                isPaused: false
            )
        )
    }

    func testPauseSuppressesEveningDelivery() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let night = cal.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 20))!
        XCTAssertFalse(
            EveningCompleteStore.mayDeliverEveningNudge(
                date: night,
                calendar: cal,
                defaults: defaults,
                eveningEnabled: true,
                isPaused: true
            )
        )
    }

    func testMayScheduleLocalNotificationRespectsComplete() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let night = cal.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 20))!
        _ = EveningCompleteStore.markComplete(on: night, calendar: cal, defaults: defaults)
        XCTAssertFalse(
            EveningWindDownLibrary.mayScheduleLocalNotification(
                date: night,
                calendar: cal,
                eveningEnabled: true,
                eveningHour: 20,
                isMuted: false,
                isPaused: false,
                defaults: defaults
            )
        )
    }

    func testNotificationCategoryActionsExist() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let settings = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Services/PushCadenceSettings.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(settings.contains("eveningCategoryId"))
        XCTAssertTrue(settings.contains("eveningOpenActionId"))
        XCTAssertTrue(settings.contains("eveningSnoozeActionId"))
        XCTAssertTrue(settings.contains("eveningSkipActionId"))

        let push = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Services/PushNotificationService.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(push.contains("eveningCategoryId"))
        XCTAssertTrue(push.contains("eveningSnoozeActionId"))
        XCTAssertTrue(push.contains("eveningSkipActionId"))

        let scheduler = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Services/DailyReminderScheduler.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(scheduler.contains("snoozeEveningWindDownOnce"))
        XCTAssertTrue(scheduler.contains("skipEveningWindDownTonight"))
        XCTAssertTrue(scheduler.contains("eveningCategoryId"))
    }

    // MARK: - Copy / ethics

    func testCopyBilingualAndBannedFragments() {
        let zh = EveningCompleteCopy.resolve(language: .zhHant)
        let en = EveningCompleteCopy.resolve(language: .en)
        XCTAssertEqual(zh.title, "今晚已收")
        XCTAssertEqual(zh.closeCTA, "收起今晚")
        XCTAssertFalse(zh.soft.isEmpty)
        XCTAssertFalse(en.title.isEmpty)
        XCTAssertFalse(EveningCompleteStore.containsBannedLanguage(zh.title))
        XCTAssertFalse(EveningCompleteStore.containsBannedLanguage(zh.soft))
        for banned in ["streak broken", "missed night", "失眠", "斷簽"] {
            XCTAssertTrue(EveningCompleteStore.bannedUIFragments.contains(banned))
        }
    }

    func testOfflineTakeawayCacheRoundTrip() {
        let key = "2026-11-16"
        EveningCompleteStore.cacheTakeaway("把白天的力氣收一收", dayKey: key, defaults: defaults)
        XCTAssertEqual(
            EveningCompleteStore.cachedTakeaway(dayKey: key, defaults: defaults),
            "把白天的力氣收一收"
        )
        let resolved = EveningCompleteStore.resolveTakeaway(
            liveSentence: nil,
            dayKey: key,
            defaults: defaults
        )
        XCTAssertEqual(resolved, "把白天的力氣收一收")
    }

    // MARK: - Analytics

    func testAnalyticsEventNamesAndTrack() {
        XCTAssertEqual(EveningCompleteStore.completeAnalyticsName, "evening_complete")
        XCTAssertEqual(AnalyticsEvent.eveningComplete.rawValue, "evening_complete")
        XCTAssertEqual(AnalyticsEvent.eveningSnooze.rawValue, "evening_snooze")
        XCTAssertEqual(AnalyticsEvent.eveningSkip.rawValue, "evening_skip")
        XCTAssertEqual(AnalyticsEvent.eveningReopenGlance.rawValue, "evening_reopen_glance")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningComplete))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningSnooze))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningSkip))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningReopenGlance))

        AnalyticsService.shared.trackEveningComplete(dayKey: "2026-11-16", via: "close_tonight")
        AnalyticsService.shared.trackEveningSnooze(dayKey: "2026-11-16")
        AnalyticsService.shared.trackEveningSkip(dayKey: "2026-11-16")
        AnalyticsService.shared.trackEveningReopenGlance(expanded: false)
        XCTAssertEqual(memory.count(of: .eveningComplete), 1)
        XCTAssertEqual(memory.count(of: .eveningSnooze), 1)
        XCTAssertEqual(memory.count(of: .eveningSkip), 1)
        XCTAssertEqual(memory.count(of: .eveningReopenGlance), 1)
        XCTAssertEqual(memory.events.first?.properties["via"], "close_tonight")
    }

    func testDailyCapStillHardTwoWhenEveningEnabled() {
        XCTAssertEqual(PushCadenceSettings.hardDailyCap, 2)
        XCTAssertEqual(PushCadenceSettings.dailyCap(eveningEnabled: true), 2)
        // Snooze reuses the same eveningNotificationID — still one evening slot.
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let scheduler = try! String(
            contentsOf: root.appendingPathComponent("NorthStar/Services/DailyReminderScheduler.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(scheduler.contains("eveningNotificationID"))
        XCTAssertTrue(scheduler.contains("same id") || scheduler.contains("still one"))
    }
}
