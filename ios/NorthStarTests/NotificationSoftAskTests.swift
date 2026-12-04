import XCTest
import UserNotifications
@testable import NorthStar

/// NS-86 — Push soft-ask after first 每日 value (opt-in quality).
@MainActor
final class NotificationSoftAskTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!
    private let suiteName = "northstar.tests.softAsk"

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        defaults.removePersistentDomain(forName: suiteName)
        memory = nil
        defaults = nil
    }

    // MARK: - AC: never before first value / not on cold launch

    func testSoftAskBlockedBeforeFirstValue() {
        XCTAssertFalse(
            NotificationPermissionCoordinator.shouldShowSoftAsk(
                osStatus: .notDetermined,
                hasSeenFirstValue: false,
                autoShowCount: 0,
                lastShownDayKey: nil,
                todayKey: "2026-10-22"
            )
        )
    }

    func testSoftAskAllowedAfterFirstValueWhenNotDetermined() {
        XCTAssertTrue(
            NotificationPermissionCoordinator.shouldShowSoftAsk(
                osStatus: .notDetermined,
                hasSeenFirstValue: true,
                autoShowCount: 0,
                lastShownDayKey: nil,
                todayKey: "2026-10-22"
            )
        )
    }

    // MARK: - AC: Later leaves notDetermined; ≤2 shows; ≥3 day spacing

    func testMaxTwoAutomaticShows() {
        XCTAssertTrue(
            NotificationPermissionCoordinator.shouldShowSoftAsk(
                osStatus: .notDetermined,
                hasSeenFirstValue: true,
                autoShowCount: 1,
                lastShownDayKey: "2026-10-18",
                todayKey: "2026-10-22"
            )
        )
        XCTAssertFalse(
            NotificationPermissionCoordinator.shouldShowSoftAsk(
                osStatus: .notDetermined,
                hasSeenFirstValue: true,
                autoShowCount: 2,
                lastShownDayKey: "2026-10-18",
                todayKey: "2026-10-22"
            )
        )
        XCTAssertEqual(NotificationPermissionCoordinator.maxAutomaticShows, 2)
        XCTAssertEqual(NotificationPermissionCoordinator.minSpacingDays, 3)
    }

    func testMinimumThreeDaySpacing() {
        XCTAssertFalse(
            NotificationPermissionCoordinator.shouldShowSoftAsk(
                osStatus: .notDetermined,
                hasSeenFirstValue: true,
                autoShowCount: 1,
                lastShownDayKey: "2026-10-20",
                todayKey: "2026-10-22"
            ),
            "2-day gap should not re-show"
        )
        XCTAssertTrue(
            NotificationPermissionCoordinator.shouldShowSoftAsk(
                osStatus: .notDetermined,
                hasSeenFirstValue: true,
                autoShowCount: 1,
                lastShownDayKey: "2026-10-19",
                todayKey: "2026-10-22"
            ),
            "3-day gap should allow second show"
        )
    }

    func testRecordSoftAskShownIncrementsAndPersistsDay() {
        NotificationPermissionCoordinator.recordSoftAskShown(
            on: date(y: 2026, m: 10, d: 22),
            defaults: defaults
        )
        XCTAssertEqual(
            NotificationPermissionCoordinator.automaticShowCount(defaults: defaults),
            1
        )
        XCTAssertEqual(
            NotificationPermissionCoordinator.lastShownDay(defaults: defaults),
            "2026-10-22"
        )
    }

    // MARK: - AC: denied → no soft-ask; Settings recovery intentional only

    func testDeniedBlocksSoftAsk() {
        XCTAssertFalse(
            NotificationPermissionCoordinator.shouldShowSoftAsk(
                osStatus: .denied,
                hasSeenFirstValue: true,
                autoShowCount: 0,
                lastShownDayKey: nil,
                todayKey: "2026-10-22"
            )
        )
        XCTAssertTrue(
            NotificationPermissionCoordinator.shouldOfferSettingsRecovery(osStatus: .denied)
        )
        XCTAssertFalse(
            NotificationPermissionCoordinator.shouldOfferSettingsRecovery(osStatus: .notDetermined)
        )
        XCTAssertFalse(
            NotificationPermissionCoordinator.shouldOfferSettingsRecovery(osStatus: .authorized)
        )
    }

    func testAuthorizedBlocksSoftAsk() {
        XCTAssertFalse(
            NotificationPermissionCoordinator.shouldShowSoftAsk(
                osStatus: .authorized,
                hasSeenFirstValue: true,
                autoShowCount: 0,
                lastShownDayKey: nil,
                todayKey: "2026-10-22"
            )
        )
    }

    /// NS-129 — provisional quiet trial may still receive upgrade soft-ask.
    func testProvisionalAllowsUpgradeSoftAsk() {
        XCTAssertTrue(
            NotificationPermissionCoordinator.shouldShowSoftAsk(
                osStatus: .provisional,
                hasSeenFirstValue: true,
                autoShowCount: 0,
                lastShownDayKey: nil,
                todayKey: "2026-10-22"
            )
        )
        XCTAssertEqual(
            NotificationPermissionGateway.softAskMode(for: .provisional),
            .upgradeFromProvisional
        )
        XCTAssertEqual(
            NotificationPermissionGateway.softAskMode(for: .notDetermined),
            .firstAllow
        )
        XCTAssertEqual(
            NotificationPermissionGateway.softAskMode(for: .denied),
            .settingsRecovery
        )
    }

    // MARK: - AC: copy — one calm morning line; no FOMO/streak/paywall

    func testSoftAskCopyBilingualAndCalm() {
        let zh = NotificationSoftAskCopy.resolve(language: .zhHant)
        XCTAssertEqual(zh.primaryCTA, "開啟晨間指引")
        XCTAssertEqual(zh.secondaryCTA, "稍後")
        XCTAssertFalse(zh.secondaryCTA.contains("拒絕"))
        // NS-115 — promise names morning category only; evening never required for Allow.
        XCTAssertTrue(zh.promise.contains("晨間指引"))
        XCTAssertFalse(zh.promise.contains("晚間必開"))
        XCTAssertEqual(zh.promise, NotificationCategorySoftAskPromise.morningOnlyZh)

        let en = NotificationSoftAskCopy.resolve(language: .en)
        XCTAssertEqual(en.primaryCTA, "Enable morning guidance")
        XCTAssertEqual(en.secondaryCTA, "Later")
        XCTAssertEqual(en.promise, NotificationCategorySoftAskPromise.morningOnlyEn)

        // NS-129 — provisional upgrade CTA.
        let upgradeZh = NotificationSoftAskCopy.resolve(
            language: .zhHant,
            mode: .upgradeFromProvisional
        )
        XCTAssertEqual(upgradeZh.primaryCTA, "改為在鎖屏輕輕提醒")
        let upgradeEn = NotificationSoftAskCopy.resolve(
            language: .en,
            mode: .upgradeFromProvisional
        )
        XCTAssertEqual(upgradeEn.primaryCTA, "Upgrade to lock-screen reminders")

        for fragment in NotificationPermissionCoordinator.bannedCopyFragments {
            XCTAssertFalse(zh.title.contains(fragment))
            XCTAssertFalse(zh.subtitle.contains(fragment))
            XCTAssertFalse(zh.promise.contains(fragment))
            XCTAssertFalse(en.title.contains(fragment))
            XCTAssertFalse(en.subtitle.contains(fragment))
            XCTAssertFalse(upgradeZh.title.contains(fragment))
            XCTAssertFalse(upgradeZh.subtitle.contains(fragment))
            XCTAssertFalse(upgradeEn.title.contains(fragment))
        }
        for fragment in NotificationCategorySoftAskPromise.bannedEveningBundleFragments {
            XCTAssertFalse(zh.promise.localizedCaseInsensitiveContains(fragment))
            XCTAssertFalse(zh.subtitle.localizedCaseInsensitiveContains(fragment))
            XCTAssertFalse(en.promise.localizedCaseInsensitiveContains(fragment))
        }
    }

    // MARK: - AC: analytics event names outside coreFunnel

    func testAnalyticsEventNames() {
        XCTAssertEqual(AnalyticsEvent.softAskShown.rawValue, "soft_ask_shown")
        XCTAssertEqual(AnalyticsEvent.softAskAccepted.rawValue, "soft_ask_accepted")
        XCTAssertEqual(AnalyticsEvent.softAskDeferred.rawValue, "soft_ask_deferred")
        XCTAssertEqual(AnalyticsEvent.osPermissionGranted.rawValue, "os_permission_granted")
        XCTAssertEqual(AnalyticsEvent.osPermissionDenied.rawValue, "os_permission_denied")
        XCTAssertEqual(AnalyticsEvent.settingsRecoveryOpened.rawValue, "settings_recovery_opened")

        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.softAskShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.softAskAccepted))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.softAskDeferred))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.osPermissionGranted))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.osPermissionDenied))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.settingsRecoveryOpened))
    }

    func testAnalyticsHelpersFire() {
        AnalyticsService.shared.trackSoftAskShown(autoShowCount: 1)
        AnalyticsService.shared.trackSoftAskAccepted()
        AnalyticsService.shared.trackSoftAskDeferred()
        AnalyticsService.shared.trackOSPermissionResult(granted: true)
        AnalyticsService.shared.trackSettingsRecoveryOpened()

        XCTAssertEqual(memory.count(of: .softAskShown), 1)
        XCTAssertEqual(memory.count(of: .softAskAccepted), 1)
        XCTAssertEqual(memory.count(of: .softAskDeferred), 1)
        XCTAssertEqual(memory.count(of: .osPermissionGranted), 1)
        XCTAssertEqual(memory.count(of: .settingsRecoveryOpened), 1)
        // Granted also emits core push_opt_in.
        XCTAssertEqual(memory.count(of: .pushOptIn), 1)
    }

    // MARK: - Source contracts: wiring + onboarding never burns dialog

    func testDailyHomeWiresSoftAskSheet() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/DailyHomeView.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("NotificationSoftAskSheet"))
        XCTAssertTrue(source.contains("considerSoftAskAfterFirstValue"))
        XCTAssertTrue(source.contains("handleSoftAskAllow"))
        XCTAssertTrue(source.contains("handleSoftAskLater"))
        XCTAssertTrue(source.contains("markFirstValueSeen"))
        XCTAssertTrue(source.contains("accessibilityReduceMotion"))
    }

    func testOnboardingDoesNotRequestAuthorizationOnComplete() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/OnboardingView.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("markInterestedInReminders"))
        XCTAssertTrue(source.contains("soft-ask owns that"))
        // finishOnboarding (NS-92 climax exit) must not invoke OS dialog.
        let completeRange = source.range(of: "func finishOnboarding")!
        let after = source[completeRange.lowerBound...]
        let end = after.range(of: "\n    private func makeDraftProfile")?.lowerBound
            ?? after.endIndex
        let completeBody = String(after[..<end])
        XCTAssertFalse(completeBody.contains("DailyReminderScheduler.requestAuthorization"))
        XCTAssertFalse(completeBody.contains("requestAuthorization"))
        XCTAssertFalse(completeBody.contains("SoftPaywall"))
    }

    func testProfileSettingsRecoveryUsesOpenSettingsURL() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/ProfileView.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("UIApplication.openSettingsURLString"))
        XCTAssertTrue(source.contains("showSettingsRecovery"))
        XCTAssertTrue(source.contains("shouldOfferSettingsRecovery"))
        XCTAssertTrue(source.contains("trackSettingsRecoveryOpened"))
    }

    // MARK: - Helpers

    private func date(y: Int, m: Int, d: Int) -> Date {
        var comps = DateComponents()
        comps.year = y
        comps.month = m
        comps.day = d
        comps.hour = 12
        return Calendar.current.date(from: comps)!
    }
}
