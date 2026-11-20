import XCTest
import SwiftData
@testable import NorthStar

/// NS-66 — Evening optional wind-down reflection card.
@MainActor
final class EveningWindDownTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!
    private let suiteName = "northstar.tests.eveningWindDown"

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        // Reset cadence prefs used by static PushCadenceSettings.
        PushCadenceSettings.eveningWindDownEnabled = false
        PushCadenceSettings.eveningHour = PushCadenceSettings.defaultEveningHour
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        defaults.removePersistentDomain(forName: suiteName)
        PushCadenceSettings.eveningWindDownEnabled = false
        PushCadenceSettings.eveningHour = PushCadenceSettings.defaultEveningHour
        memory = nil
        defaults = nil
    }

    // MARK: - AC: Profile toggle default OFF

    func testEveningWindDownDefaultsOff() {
        UserDefaults.standard.removeObject(forKey: "northstar.push.eveningWindDown")
        XCTAssertFalse(PushCadenceSettings.eveningWindDownEnabled)
        XCTAssertEqual(PushCadenceSettings.defaultEveningHour, 20)
        XCTAssertEqual(EveningWindDownLibrary.allowedEveningHours, [19, 20, 21])
    }

    func testProfileWiresEveningToggleAndWindow() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let profile = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/ProfileView.swift"),
            encoding: .utf8
        )
        // NS-115 — Profile category label is 「晚間收束」 (benefit copy); card may still say 收心.
        XCTAssertTrue(profile.contains("晚間收束") || profile.contains("NotificationCategory.eveningWindDown"))
        XCTAssertTrue(profile.contains("profile.eveningWindDown"))
        XCTAssertTrue(profile.contains("profile.eveningWindow"))
        XCTAssertTrue(profile.contains("EveningWindDownLibrary.allowedEveningHours"))
        // Evening is independent of morning — no disabled(!remindersOn) coupling.
        XCTAssertFalse(profile.contains("disabled(!remindersOn)"))
    }

    // MARK: - AC: Evening card — question + dual sentence

    func testEveningCardHasQuestionAndDualSentence() {
        let guidance = DailyGuidance(
            headline: "順著這股氣走，不必用力",
            body: "今日甲木遇流日甲子。",
            focus: "遷移",
            doList: ["散步"],
            dontList: ["硬撐"],
            categories: [],
            invitation: "輕輕收工",
            dayMasterLabelZh: "甲木",
            dayPillarLabel: "甲子",
            tenGodZh: "食神"
        )
        let content = EveningWindDownLibrary.resolve(guidance: guidance)
        XCTAssertFalse(content.questionZh.isEmpty)
        XCTAssertFalse(content.dualSentenceZh.isEmpty)
        XCTAssertTrue(content.dualSentenceZh.contains("甲木") || content.dualSentenceZh.contains("甲子") || content.dualSentenceZh.contains("遷移"))
        XCTAssertFalse(EveningWindDownLibrary.containsBannedLanguage(content.questionZh))
        XCTAssertFalse(EveningWindDownLibrary.containsBannedLanguage(content.dualSentenceZh))
    }

    func testDailyHomeWiresEveningCardWhenEnabled() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let daily = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("PushCadenceSettings.eveningWindDownEnabled"))
        XCTAssertTrue(daily.contains("EveningWindDownCard"))
        XCTAssertTrue(daily.contains("eveningWindDownSection"))
        let card = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/EveningWindDownCard.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(card.contains("eveningWindDown.question"))
        XCTAssertTrue(card.contains("eveningWindDown.dualSentence"))
        XCTAssertFalse(card.contains("ShareLink("))
        XCTAssertFalse(card.contains("UIActivityViewController"))
    }

    // MARK: - AC: Local notification only if toggle on + window

    func testLocalNotificationRequiresOptInAndWindow() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Taipei")!
        let atEight = cal.date(from: DateComponents(year: 2026, month: 10, day: 13, hour: 20))!

        XCTAssertFalse(
            EveningWindDownLibrary.mayScheduleLocalNotification(
                date: atEight,
                calendar: cal,
                eveningEnabled: false,
                eveningHour: 20,
                isMuted: false
            )
        )
        XCTAssertTrue(
            EveningWindDownLibrary.mayScheduleLocalNotification(
                date: atEight,
                calendar: cal,
                eveningEnabled: true,
                eveningHour: 20,
                isMuted: false
            )
        )
        XCTAssertFalse(
            EveningWindDownLibrary.mayScheduleLocalNotification(
                date: atEight,
                calendar: cal,
                eveningEnabled: true,
                eveningHour: 19,
                isMuted: false
            ),
            "Wrong hour must not fire"
        )
        XCTAssertFalse(
            EveningWindDownLibrary.mayScheduleLocalNotification(
                date: atEight,
                calendar: cal,
                eveningEnabled: true,
                eveningHour: 20,
                isMuted: true
            )
        )
    }

    func testSchedulerUsesUserChosenHourAndCountsTowardCap() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let scheduler = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Services/DailyReminderScheduler.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(scheduler.contains("eveningWindDownEnabled"))
        XCTAssertTrue(scheduler.contains("mayScheduleLocalNotification"))
        XCTAssertTrue(scheduler.contains("PushCadenceSettings.eveningHour"))
        XCTAssertEqual(PushCadenceSettings.dailyCap(eveningEnabled: true), 2)
        XCTAssertEqual(PushCadenceSettings.dailyCap(eveningEnabled: false), 1)
    }

    // MARK: - AC: Private journal SwiftData — no social share

    func testJournalUpsertAndPrivateByDefault() throws {
        let schema = Schema([EveningJournalEntry.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = ModelContext(container)

        let saved = try EveningJournalStore.save(
            dayKey: "2026-10-13",
            profileId: nil,
            noteText: "今天先把一件小事放下。",
            in: context,
            existing: []
        )
        XCTAssertNotNil(saved)
        XCTAssertEqual(saved?.noteText, "今天先把一件小事放下。")

        let fetch = FetchDescriptor<EveningJournalEntry>()
        let entries = try context.fetch(fetch)
        XCTAssertEqual(entries.count, 1)

        // Empty save deletes.
        let cleared = try EveningJournalStore.save(
            dayKey: "2026-10-13",
            profileId: nil,
            noteText: "   ",
            in: context,
            existing: entries
        )
        XCTAssertNil(cleared)
        XCTAssertEqual(try context.fetch(fetch).count, 0)
    }

    func testSchemaRegistersEveningJournal() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let app = try String(
            contentsOf: root.appendingPathComponent("NorthStar/NorthStarApp.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(app.contains("EveningJournalEntry.self"))
        XCTAssertTrue(app.contains("northstar-v5"))
    }

    // MARK: - Analytics companions (outside core funnel)

    func testAnalyticsEveningEventsOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.eveningWindDownShown.rawValue, "evening_wind_down_shown")
        XCTAssertEqual(AnalyticsEvent.eveningJournalSaved.rawValue, "evening_journal_saved")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningWindDownShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningJournalSaved))

        AnalyticsService.shared.trackEveningWindDownShown(dayKey: "2026-10-13")
        AnalyticsService.shared.trackEveningJournalSaved(dayKey: "2026-10-13")
        let names = memory.events.map(\.name)
        XCTAssertTrue(names.contains("evening_wind_down_shown"))
        XCTAssertTrue(names.contains("evening_journal_saved"))
    }
}
