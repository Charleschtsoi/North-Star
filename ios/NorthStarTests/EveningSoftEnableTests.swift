import XCTest
@testable import NorthStar

/// NS-97 — evening soft-enable after 「今日已讀」.
@MainActor
final class EveningSoftEnableTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var memory: MemoryAnalyticsClient!
    private var priorEveningEnabled: Bool = false
    private var priorEveningHour: Int = 20

    override func setUp() async throws {
        suiteName = "northstar.tests.eveningSoft.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        priorEveningEnabled = PushCadenceSettings.eveningWindDownEnabled
        priorEveningHour = PushCadenceSettings.eveningHour
        PushCadenceSettings.eveningWindDownEnabled = false
        PushCadenceSettings.eveningHour = EveningWindDownLibrary.defaultEveningHour
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        PushCadenceSettings.eveningWindDownEnabled = priorEveningEnabled
        PushCadenceSettings.eveningHour = priorEveningHour
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        memory = nil
    }

    // MARK: - AC: trigger after ritual; never mid-read; never if evening ON

    func testBlockedBeforeRitualComplete() {
        XCTAssertFalse(
            EveningSoftEnable.shouldShow(
                ritualComplete: false,
                eveningEnabled: false,
                isCompleted: false,
                hasShownOnce: false,
                declinedAt: nil,
                retryUsed: false
            )
        )
    }

    func testSkippedWhenEveningAlreadyEnabled() {
        XCTAssertFalse(
            EveningSoftEnable.shouldShow(
                ritualComplete: true,
                eveningEnabled: true,
                isCompleted: false,
                hasShownOnce: false,
                declinedAt: nil,
                retryUsed: false
            )
        )
    }

    func testAllowedAfterRitualWhenEveningOff() {
        XCTAssertTrue(
            EveningSoftEnable.evaluate(
                ritualComplete: true,
                eveningEnabled: false,
                defaults: defaults
            )
        )
    }

    // MARK: - AC: decline → at most one retry ≥7 days later

    func testDeclineThenRetryAfterSevenDays() {
        XCTAssertTrue(
            EveningSoftEnable.evaluate(
                ritualComplete: true,
                eveningEnabled: false,
                defaults: defaults
            )
        )
        EveningSoftEnable.recordPresented(defaults: defaults)
        let declined = Date(timeIntervalSince1970: 1_700_000_000)
        EveningSoftEnable.decline(at: declined, defaults: defaults)

        // Immediately after decline — no second show.
        XCTAssertFalse(
            EveningSoftEnable.evaluate(
                ritualComplete: true,
                eveningEnabled: false,
                now: declined.addingTimeInterval(86_400),
                defaults: defaults
            )
        )

        let retryDay = Calendar.current.date(byAdding: .day, value: 7, to: declined)!
        XCTAssertTrue(
            EveningSoftEnable.evaluate(
                ritualComplete: true,
                eveningEnabled: false,
                now: retryDay,
                defaults: defaults
            )
        )

        // Present retry → consume retry slot.
        EveningSoftEnable.recordPresented(defaults: defaults)
        EveningSoftEnable.decline(at: retryDay, defaults: defaults)
        XCTAssertTrue(EveningSoftEnable.isCompleted(defaults: defaults))
        XCTAssertFalse(
            EveningSoftEnable.evaluate(
                ritualComplete: true,
                eveningEnabled: false,
                now: retryDay.addingTimeInterval(86_400 * 14),
                defaults: defaults
            )
        )
    }

    func testAcceptEnablesEveningWithoutCompletingMidRead() {
        EveningSoftEnable.recordPresented(defaults: defaults)
        EveningSoftEnable.accept(eveningHour: 19, defaults: defaults)
        XCTAssertTrue(PushCadenceSettings.eveningWindDownEnabled)
        XCTAssertEqual(PushCadenceSettings.eveningHour, 19)
        XCTAssertTrue(EveningSoftEnable.isCompleted(defaults: defaults))
        XCTAssertFalse(
            EveningSoftEnable.evaluate(
                ritualComplete: true,
                eveningEnabled: true,
                defaults: defaults
            )
        )
    }

    func testAcceptClampsHourToAllowedEveningWindow() {
        EveningSoftEnable.accept(eveningHour: 23, defaults: defaults)
        XCTAssertEqual(PushCadenceSettings.eveningHour, EveningWindDownLibrary.defaultEveningHour)
        XCTAssertTrue(PushCadenceSettings.eveningWindDownEnabled)
    }

    // MARK: - AC: copy calm / bilingual; ban sleep anxiety

    func testCopyCompositionBilingualAndCalm() {
        let zh = EveningSoftEnableCopy.resolve(language: .zhHant)
        XCTAssertEqual(zh.headline, "今晚想輕輕回顧嗎？")
        XCTAssertEqual(zh.primaryCTA, "開啟今晚回顧")
        XCTAssertEqual(zh.secondaryCTA, "不用了")
        XCTAssertFalse(zh.body.isEmpty)
        XCTAssertLessThanOrEqual(zh.body.count, 80)

        let en = EveningSoftEnableCopy.resolve(language: .en)
        XCTAssertEqual(en.primaryCTA, "Enable tonight’s wind-down")
        XCTAssertEqual(en.secondaryCTA, "No thanks")

        for fragment in EveningSoftEnable.bannedCopyFragments {
            XCTAssertFalse(zh.headline.contains(fragment), fragment)
            XCTAssertFalse(zh.body.contains(fragment), fragment)
            XCTAssertFalse(en.headline.lowercased().contains(fragment.lowercased()), fragment)
            XCTAssertFalse(en.body.lowercased().contains(fragment.lowercased()), fragment)
        }
    }

    // MARK: - AC: analytics outside coreFunnel

    func testAnalyticsEventNames() {
        XCTAssertEqual(AnalyticsEvent.eveningSoftEnableShown.rawValue, "evening_soft_enable_shown")
        XCTAssertEqual(AnalyticsEvent.eveningSoftEnableAccept.rawValue, "evening_soft_enable_accept")
        XCTAssertEqual(AnalyticsEvent.eveningSoftEnableDecline.rawValue, "evening_soft_enable_decline")
        XCTAssertEqual(AnalyticsEvent.eveningColdOpen.rawValue, "evening_cold_open")
        XCTAssertEqual(EveningSoftEnable.AnalyticsName.shown, "evening_soft_enable_shown")

        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningSoftEnableShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningSoftEnableAccept))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningSoftEnableDecline))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningColdOpen))
    }

    func testAnalyticsHelpersFire() {
        AnalyticsService.shared.trackEveningSoftEnableShown(trigger: "ritual_complete")
        AnalyticsService.shared.trackEveningSoftEnableAccept(eveningHour: 20)
        AnalyticsService.shared.trackEveningSoftEnableDecline()
        AnalyticsService.shared.trackEveningColdOpen(daypart: "evening")

        XCTAssertEqual(memory.count(of: .eveningSoftEnableShown), 1)
        XCTAssertEqual(memory.count(of: .eveningSoftEnableAccept), 1)
        XCTAssertEqual(memory.count(of: .eveningSoftEnableDecline), 1)
        XCTAssertEqual(memory.count(of: .eveningColdOpen), 1)
    }

    // MARK: - AC: Daily wiring + sheet; no OS permission on accept path

    func testDailyHomeWiresEveningSoftEnable() throws {
        let root = try sourceRoot()
        let daily = try String(contentsOf: root
            .appendingPathComponent("NorthStar/Views/DailyHomeView.swift"), encoding: .utf8)
        XCTAssertTrue(daily.contains("EveningSoftEnableSheet"))
        XCTAssertTrue(daily.contains("considerEveningSoftEnable"))
        XCTAssertTrue(daily.contains("handleEveningSoftAccept"))
        XCTAssertTrue(daily.contains("handleEveningSoftDecline"))
        XCTAssertTrue(daily.contains("EveningSoftEnable.accept"))
        // Must not request OS auth from evening soft-enable accept path.
        let acceptBody = extractFunctionBody(named: "handleEveningSoftAccept", from: daily)
        XCTAssertFalse(acceptBody.contains("requestOSAuthorization"))
        XCTAssertFalse(acceptBody.contains("requestAuthorization"))
        XCTAssertFalse(acceptBody.contains("UNUserNotificationCenter"))
    }

    func testSheetComposition() throws {
        let root = try sourceRoot()
        let sheet = try String(contentsOf: root
            .appendingPathComponent("NorthStar/Views/EveningSoftEnableSheet.swift"), encoding: .utf8)
        XCTAssertTrue(sheet.contains("struct EveningSoftEnableSheet"))
        XCTAssertTrue(sheet.contains("eveningSoft.headline"))
        XCTAssertTrue(sheet.contains("eveningSoft.body"))
        XCTAssertTrue(sheet.contains("eveningSoft.hourPicker"))
        XCTAssertTrue(sheet.contains("eveningSoft.primaryCTA"))
        XCTAssertTrue(sheet.contains("eveningSoft.secondaryCTA"))
        XCTAssertTrue(sheet.contains("InkWashBackground"))
    }

    // MARK: - Helpers

    private func sourceRoot() throws -> URL {
        let thisFile = URL(fileURLWithPath: #filePath)
        return thisFile
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func extractFunctionBody(named name: String, from source: String) -> String {
        guard let start = source.range(of: "func \(name)") else { return "" }
        let tail = source[start.lowerBound...]
        guard let open = tail.firstIndex(of: "{") else { return String(tail.prefix(800)) }
        return String(tail[open...].prefix(1200))
    }
}
