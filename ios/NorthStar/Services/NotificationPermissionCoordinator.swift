import Foundation
import UserNotifications

/// Pre-permission soft-ask timing + persistence (NS-86).
///
/// Never burns the iOS one-shot dialog on cold launch. Soft-ask runs only after
/// the user has seen first 每日 / identity value, with ≤2 automatic shows and
/// ≥3 local days between automatic shows. 「稍後」 keeps `notDetermined`.
enum NotificationPermissionCoordinator {
    /// Maximum automatic soft-ask presentations (acceptance ≤2).
    static let maxAutomaticShows = 2
    /// Minimum local calendar days between automatic shows (acceptance ≥3).
    static let minSpacingDays = 3

    static let autoShowCountKey = "northstar.softAsk.autoShowCount"
    static let lastShownDayKey = "northstar.softAsk.lastShownDay"
    static let hasSeenFirstValueKey = "northstar.softAsk.hasSeenFirstValue"
    /// Onboarding interest toggle — does **not** call OS `requestAuthorization`.
    static let interestedInRemindersKey = "northstar.softAsk.interestedInReminders"

    /// Analytics event names (also mirrored on `AnalyticsEvent`).
    enum AnalyticsName {
        static let softAskShown = "soft_ask_shown"
        static let softAskAccepted = "soft_ask_accepted"
        static let softAskDeferred = "soft_ask_deferred"
        static let osPermissionGranted = "os_permission_granted"
        static let osPermissionDenied = "os_permission_denied"
        static let settingsRecoveryOpened = "settings_recovery_opened"
        /// NS-129 — normalized auth status after first Daily value / soft-ask.
        static let pushAuthStatus = "push_auth_status"
        static let pushProvisionalGranted = "push_provisional_granted"
        static let pushUpgradeSoftAskShown = "push_upgrade_soft_ask_shown"
        static let pushUpgradeSoftAskAccepted = "push_upgrade_soft_ask_accepted"
        static let pushUpgradeSoftAskDeclined = "push_upgrade_soft_ask_declined"
    }

    /// Copy fragments banned on soft-ask (FOMO / streak / paywall).
    static let bannedCopyFragments: [String] = [
        "錯過", "再不看", "連續", "斷簽", "破功", "streak",
        "升級", "訂閱", "Premium", "付費", "限時",
        "大吉", "大凶", "厄運", "災難",
    ]

    // MARK: - Day keys

    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
    }

    static func daysBetween(
        lastShownDayKey: String,
        todayKey: String,
        calendar: Calendar = .current
    ) -> Int? {
        guard let last = parseDayKey(lastShownDayKey, calendar: calendar),
              let today = parseDayKey(todayKey, calendar: calendar)
        else { return nil }
        return calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: last),
            to: calendar.startOfDay(for: today)
        ).day
    }

    private static func parseDayKey(_ key: String, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var comps = DateComponents()
        comps.year = parts[0]
        comps.month = parts[1]
        comps.day = parts[2]
        comps.hour = 12
        return calendar.date(from: comps)
    }

    // MARK: - Persistence

    static func hasSeenFirstValue(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: hasSeenFirstValueKey)
    }

    /// Mark that the user saw today's guidance / dual identity at least once.
    static func markFirstValueSeen(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: hasSeenFirstValueKey)
    }

    static func automaticShowCount(defaults: UserDefaults = .standard) -> Int {
        defaults.integer(forKey: autoShowCountKey)
    }

    static func lastShownDay(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: lastShownDayKey)
    }

    static func interestedInReminders(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: interestedInRemindersKey)
    }

    /// Onboarding may record interest without calling the OS dialog.
    static func markInterestedInReminders(_ interested: Bool, defaults: UserDefaults = .standard) {
        defaults.set(interested, forKey: interestedInRemindersKey)
    }

    // MARK: - Decision

    /// Whether an automatic soft-ask may present.
    ///
    /// Requires: OS `notDetermined` **or** `provisional` (NS-129 upgrade),
    /// first value seen, show count &lt; 2, and ≥3 days since last automatic
    /// show (if any). Denied → Settings recovery only (never soft-ask Allow).
    static func shouldShowSoftAsk(
        osStatus: UNAuthorizationStatus,
        hasSeenFirstValue: Bool,
        autoShowCount: Int,
        lastShownDayKey: String?,
        todayKey: String,
        calendar: Calendar = .current
    ) -> Bool {
        let kind = NotificationPermissionGateway.authKind(from: osStatus)
        guard kind == .notDetermined || kind == .provisional else { return false }
        guard hasSeenFirstValue else { return false }
        guard autoShowCount < maxAutomaticShows else { return false }
        if let lastShownDayKey, !lastShownDayKey.isEmpty {
            guard let gap = daysBetween(
                lastShownDayKey: lastShownDayKey,
                todayKey: todayKey,
                calendar: calendar
            ), gap >= minSpacingDays
            else { return false }
        }
        return true
    }

    /// Evaluate using persisted keys + injected OS status (testable).
    static func evaluate(
        osStatus: UNAuthorizationStatus,
        now: Date = .now,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) -> Bool {
        shouldShowSoftAsk(
            osStatus: osStatus,
            hasSeenFirstValue: hasSeenFirstValue(defaults: defaults),
            autoShowCount: automaticShowCount(defaults: defaults),
            lastShownDayKey: lastShownDay(defaults: defaults),
            todayKey: dayKey(for: now, calendar: calendar),
            calendar: calendar
        )
    }

    /// Soft-ask must not show when OS already denied / Turned Off (Settings only).
    ///
    /// NS-129 — provisional Turn Off lands as `.denied`; never re-fire standard prompt.
    static func shouldOfferSettingsRecovery(osStatus: UNAuthorizationStatus) -> Bool {
        NotificationPermissionGateway.shouldOfferSettingsRecovery(osStatus: osStatus)
    }

    // MARK: - Side effects

    /// Record an automatic soft-ask presentation (increments count + day key).
    static func recordSoftAskShown(
        on date: Date = .now,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) {
        let count = automaticShowCount(defaults: defaults) + 1
        defaults.set(count, forKey: autoShowCountKey)
        defaults.set(dayKey(for: date, calendar: calendar), forKey: lastShownDayKey)
    }

    /// 「稍後」 — leave OS `notDetermined`; count already incremented on show.
    static func recordDeferred() {
        // Spacing / cap already applied via `recordSoftAskShown`.
    }

    /// Read current notification authorization (async; for production paths).
    static func currentAuthorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Soft-ask Allow → OS dialog. Returns whether permission was granted.
    ///
    /// This is the **only** automatic path that may call non-provisional
    /// `requestAuthorization` (never from onboarding — NS-93).
    static func requestOSAuthorizationFromSoftAsk() async -> Bool {
        await NotificationPermissionGateway.requestFirstAllowFromSoftAsk()
    }

    /// Soft-ask upgrade CTA while provisional → alert authorization (NS-129).
    ///
    /// Requests **without** `.provisional`. Do not call from onboarding.
    static func requestAlertUpgradeFromSoftAsk() async -> Bool {
        await NotificationPermissionGateway.requestAlertUpgradeFromSoftAsk()
    }
}
