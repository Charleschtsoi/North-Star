import Foundation
import UserNotifications

/// Central notification authorization gateway (NS-129).
///
/// Branches provisional quiet trial → soft-ask upgrade → Settings recovery.
/// Never burns the interruptive OS dialog from onboarding (NS-93).
enum NotificationPermissionGateway {
    /// Persists that we already attempted provisional after first Daily value.
    static let provisionalAttemptedKey = "northstar.push.provisionalAttempted"

    /// Soft-ask presentation mode based on OS authorization.
    enum SoftAskMode: String, Equatable, Sendable {
        /// Still undecided — first Allow soft-ask (NS-86).
        case firstAllow
        /// Quiet Notification Center trial — upgrade to lock-screen alerts.
        case upgradeFromProvisional
        /// User denied / Turned Off — Settings deep-link only.
        case settingsRecovery
        /// Fully authorized — no soft-ask.
        case none
    }

    /// Normalized auth kind for analytics + Profile copy.
    enum AuthKind: String, Equatable, Sendable {
        case notDetermined
        case provisional
        case authorized
        case denied

        /// Analytics `push_auth_status` property value.
        var analyticsValue: String { rawValue }
    }

    // MARK: - Mapping

    /// Map `UNAuthorizationStatus` → product auth kind.
    static func authKind(from status: UNAuthorizationStatus) -> AuthKind {
        switch status {
        case .notDetermined:
            return .notDetermined
        case .provisional:
            return .provisional
        case .denied:
            return .denied
        case .authorized, .ephemeral:
            return .authorized
        @unknown default:
            return .denied
        }
    }

    /// Soft-ask / Settings mode for a given OS status.
    static func softAskMode(for status: UNAuthorizationStatus) -> SoftAskMode {
        switch authKind(from: status) {
        case .notDetermined:
            return .firstAllow
        case .provisional:
            return .upgradeFromProvisional
        case .denied:
            return .settingsRecovery
        case .authorized:
            return .none
        }
    }

    // MARK: - Profile status copy (繁中 primary)

    static let profileProvisionalZh = "通知中心試用中"
    static let profileProvisionalEn = "Notification Center trial"
    static let profileAuthorizedZh = "鎖屏提醒已開"
    static let profileAuthorizedEn = "Lock-screen reminders on"
    static let profileDeniedZh = "已關閉"
    static let profileDeniedEn = "Off"
    static let profileNotDeterminedZh = "尚未選擇"
    static let profileNotDeterminedEn = "Not chosen yet"

    /// Honest Profile status row for the current auth kind.
    static func profileStatusLabel(
        kind: AuthKind,
        language: AppPreferencesStore.Language
    ) -> String {
        switch (kind, language) {
        case (.provisional, .zhHant): return profileProvisionalZh
        case (.provisional, .en): return profileProvisionalEn
        case (.authorized, .zhHant): return profileAuthorizedZh
        case (.authorized, .en): return profileAuthorizedEn
        case (.denied, .zhHant): return profileDeniedZh
        case (.denied, .en): return profileDeniedEn
        case (.notDetermined, .zhHant): return profileNotDeterminedZh
        case (.notDetermined, .en): return profileNotDeterminedEn
        }
    }

    // MARK: - Persistence

    static func hasAttemptedProvisional(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: provisionalAttemptedKey)
    }

    static func markProvisionalAttempted(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: provisionalAttemptedKey)
    }

    // MARK: - Provisional request (quiet; no interruptive dialog)

    /// After first Daily value: request provisional once while still `.notDetermined`.
    ///
    /// Returns whether the OS granted provisional (status becomes `.provisional`).
    /// Does **not** show the interruptive system Allow dialog.
    @discardableResult
    static func requestProvisionalIfEligible(
        osStatus: UNAuthorizationStatus,
        defaults: UserDefaults = .standard
    ) async -> Bool {
        guard osStatus == .notDetermined else { return false }
        guard !hasAttemptedProvisional(defaults: defaults) else { return false }
        markProvisionalAttempted(defaults: defaults)
        let granted = await DailyReminderScheduler.requestProvisionalAuthorization()
        return granted
    }

    /// Soft-ask Yes from provisional → alert upgrade **without** `.provisional`.
    ///
    /// Only call after the user taps the upgrade CTA (never from onboarding).
    static func requestAlertUpgradeFromSoftAsk() async -> Bool {
        await DailyReminderScheduler.requestAuthorization()
    }

    /// Soft-ask Yes from `.notDetermined` → standard OS dialog (NS-86).
    static func requestFirstAllowFromSoftAsk() async -> Bool {
        await DailyReminderScheduler.requestAuthorization()
    }

    /// Whether scheduling must stay morning-only (no evening / badge FOMO).
    static func isProvisionalQuietTrial(osStatus: UNAuthorizationStatus) -> Bool {
        osStatus == .provisional
    }

    /// Turn Off on a provisional notification lands as `.denied` — Settings only.
    ///
    /// Do **not** immediately re-fire a standard `requestAuthorization` prompt
    /// (OneSignal hazard: denying the standard prompt also kills provisional).
    static func shouldOfferSettingsRecovery(osStatus: UNAuthorizationStatus) -> Bool {
        authKind(from: osStatus) == .denied
    }
}
