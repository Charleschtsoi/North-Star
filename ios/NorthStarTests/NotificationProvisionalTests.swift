import XCTest
import UserNotifications
@testable import NorthStar

/// NS-129 — provisional quiet trial → soft-ask upgrade.
@MainActor
final class NotificationProvisionalTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!
    private let suiteName = "northstar.tests.provisional"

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

    // MARK: - Auth kind + Profile status

    func testAuthKindMapping() {
        XCTAssertEqual(
            NotificationPermissionGateway.authKind(from: .notDetermined),
            .notDetermined
        )
        XCTAssertEqual(
            NotificationPermissionGateway.authKind(from: .provisional),
            .provisional
        )
        XCTAssertEqual(
            NotificationPermissionGateway.authKind(from: .authorized),
            .authorized
        )
        XCTAssertEqual(
            NotificationPermissionGateway.authKind(from: .denied),
            .denied
        )
        XCTAssertEqual(
            NotificationPermissionGateway.authKind(from: .ephemeral),
            .authorized
        )
    }

    func testProfileStatusLabelsTraditionalChinese() {
        XCTAssertEqual(
            NotificationPermissionGateway.profileStatusLabel(
                kind: .provisional,
                language: .zhHant
            ),
            "通知中心試用中"
        )
        XCTAssertEqual(
            NotificationPermissionGateway.profileStatusLabel(
                kind: .authorized,
                language: .zhHant
            ),
            "鎖屏提醒已開"
        )
        XCTAssertEqual(
            NotificationPermissionGateway.profileStatusLabel(
                kind: .denied,
                language: .zhHant
            ),
            "已關閉"
        )
    }

    func testProfileStatusLabelsEnglish() {
        XCTAssertEqual(
            NotificationPermissionGateway.profileStatusLabel(
                kind: .provisional,
                language: .en
            ),
            "Notification Center trial"
        )
        XCTAssertEqual(
            NotificationPermissionGateway.profileStatusLabel(
                kind: .authorized,
                language: .en
            ),
            "Lock-screen reminders on"
        )
        XCTAssertEqual(
            NotificationPermissionGateway.profileStatusLabel(
                kind: .denied,
                language: .en
            ),
            "Off"
        )
    }

    // MARK: - Soft-ask mode branching

    func testSoftAskModeBranches() {
        XCTAssertEqual(
            NotificationPermissionGateway.softAskMode(for: .notDetermined),
            .firstAllow
        )
        XCTAssertEqual(
            NotificationPermissionGateway.softAskMode(for: .provisional),
            .upgradeFromProvisional
        )
        XCTAssertEqual(
            NotificationPermissionGateway.softAskMode(for: .denied),
            .settingsRecovery
        )
        XCTAssertEqual(
            NotificationPermissionGateway.softAskMode(for: .authorized),
            .none
        )
    }

    func testTurnOffTreatedAsDeniedSettingsOnly() {
        XCTAssertTrue(
            NotificationPermissionGateway.shouldOfferSettingsRecovery(osStatus: .denied)
        )
        XCTAssertFalse(
            NotificationPermissionGateway.shouldOfferSettingsRecovery(osStatus: .provisional)
        )
        XCTAssertFalse(
            NotificationPermissionCoordinator.shouldShowSoftAsk(
                osStatus: .denied,
                hasSeenFirstValue: true,
                autoShowCount: 0,
                lastShownDayKey: nil,
                todayKey: "2026-12-04"
            )
        )
    }

    // MARK: - Provisional attempt once

    func testProvisionalAttemptedPersistence() {
        XCTAssertFalse(
            NotificationPermissionGateway.hasAttemptedProvisional(defaults: defaults)
        )
        NotificationPermissionGateway.markProvisionalAttempted(defaults: defaults)
        XCTAssertTrue(
            NotificationPermissionGateway.hasAttemptedProvisional(defaults: defaults)
        )
    }

    func testProvisionalQuietTrialFlag() {
        XCTAssertTrue(
            NotificationPermissionGateway.isProvisionalQuietTrial(osStatus: .provisional)
        )
        XCTAssertFalse(
            NotificationPermissionGateway.isProvisionalQuietTrial(osStatus: .authorized)
        )
        XCTAssertFalse(
            NotificationPermissionGateway.isProvisionalQuietTrial(osStatus: .notDetermined)
        )
    }

    // MARK: - Upgrade copy

    func testUpgradeCopyHasLockScreenCTA() {
        let zh = NotificationSoftAskCopy.resolve(
            language: .zhHant,
            mode: .upgradeFromProvisional
        )
        XCTAssertEqual(zh.primaryCTA, "改為在鎖屏輕輕提醒")
        XCTAssertTrue(zh.subtitle.contains("通知中心"))
        XCTAssertEqual(zh.secondaryCTA, "稍後")
        for fragment in NotificationPermissionCoordinator.bannedCopyFragments {
            XCTAssertFalse(zh.title.contains(fragment), fragment)
            XCTAssertFalse(zh.subtitle.contains(fragment), fragment)
        }
    }

    // MARK: - Analytics

    func testAnalyticsEventNamesOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.pushAuthStatus.rawValue, "push_auth_status")
        XCTAssertEqual(
            AnalyticsEvent.pushProvisionalGranted.rawValue,
            "push_provisional_granted"
        )
        XCTAssertEqual(
            AnalyticsEvent.pushUpgradeSoftAskShown.rawValue,
            "push_upgrade_soft_ask_shown"
        )
        XCTAssertEqual(
            AnalyticsEvent.pushUpgradeSoftAskAccepted.rawValue,
            "push_upgrade_soft_ask_accepted"
        )
        XCTAssertEqual(
            AnalyticsEvent.pushUpgradeSoftAskDeclined.rawValue,
            "push_upgrade_soft_ask_declined"
        )
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushAuthStatus))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushProvisionalGranted))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushUpgradeSoftAskShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushUpgradeSoftAskAccepted))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushUpgradeSoftAskDeclined))
    }

    func testAnalyticsHelpersFire() {
        AnalyticsService.shared.trackPushAuthStatus(.provisional)
        AnalyticsService.shared.trackPushProvisionalGranted()
        AnalyticsService.shared.trackPushUpgradeSoftAskShown(autoShowCount: 1)
        AnalyticsService.shared.trackPushUpgradeSoftAskAccepted()
        AnalyticsService.shared.trackPushUpgradeSoftAskDeclined()

        XCTAssertEqual(memory.count(of: .pushAuthStatus), 1)
        XCTAssertEqual(memory.count(of: .pushProvisionalGranted), 1)
        XCTAssertEqual(memory.count(of: .pushUpgradeSoftAskShown), 1)
        XCTAssertEqual(memory.count(of: .pushUpgradeSoftAskAccepted), 1)
        XCTAssertEqual(memory.count(of: .pushUpgradeSoftAskDeclined), 1)
    }

    // MARK: - Source contracts

    func testGatewayAndSchedulerWireProvisional() throws {
        let root = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let gateway = try String(
            contentsOf: root.appendingPathComponent(
                "NorthStar/Services/NotificationPermissionGateway.swift"
            ),
            encoding: .utf8
        )
        XCTAssertTrue(gateway.contains("enum NotificationPermissionGateway"))
        XCTAssertTrue(gateway.contains("requestProvisionalIfEligible"))
        XCTAssertTrue(gateway.contains("通知中心試用中"))
        XCTAssertTrue(gateway.contains("鎖屏提醒已開"))
        XCTAssertTrue(gateway.contains("已關閉"))

        let scheduler = try String(
            contentsOf: root.appendingPathComponent(
                "NorthStar/Services/DailyReminderScheduler.swift"
            ),
            encoding: .utf8
        )
        XCTAssertTrue(scheduler.contains("requestProvisionalAuthorization"))
        XCTAssertTrue(scheduler.contains(".provisional"))
        XCTAssertTrue(scheduler.contains("provisionalQuietTrial"))
        XCTAssertTrue(scheduler.contains("content.badge = nil"))

        let daily = try String(
            contentsOf: root.appendingPathComponent(
                "NorthStar/Views/DailyHomeView.swift"
            ),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("requestProvisionalIfEligible"))
        XCTAssertTrue(daily.contains("upgradeFromProvisional"))
        XCTAssertTrue(daily.contains("requestAlertUpgradeFromSoftAsk"))

        let onboarding = try String(
            contentsOf: root.appendingPathComponent(
                "NorthStar/Views/OnboardingView.swift"
            ),
            encoding: .utf8
        )
        let completeRange = onboarding.range(of: "func finishOnboarding")!
        let after = onboarding[completeRange.lowerBound...]
        let end = after.range(of: "\n    private func makeDraftProfile")?.lowerBound
            ?? after.endIndex
        let completeBody = String(after[..<end])
        XCTAssertFalse(completeBody.contains("requestAuthorization"))
        XCTAssertFalse(completeBody.contains("requestProvisionalAuthorization"))

        let profile = try String(
            contentsOf: root.appendingPathComponent(
                "NorthStar/Views/ProfileView.swift"
            ),
            encoding: .utf8
        )
        XCTAssertTrue(profile.contains("profile.pushAuthStatus"))
        XCTAssertTrue(profile.contains("refreshPushAuthStatus"))
        XCTAssertTrue(profile.contains("通知中心試用中") || profile.contains("profileStatusLabel"))
    }
}
