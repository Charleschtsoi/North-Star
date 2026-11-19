import Foundation
import UserNotifications

/// NS-100 — suppress morning Daily nudge when the ritual is already done.
///
/// ## Ritual-done signal (local civil day)
/// Counts as done when **either**:
/// 1. `daily_open` was recorded for today's local day key (`WelcomeBackPolicy`), or
/// 2. 「今日已讀」 / morning ritual complete (`MorningRitualStore`, NS-78).
///
/// Precedence for whether a morning nudge may fire (server + client):
/// **Pause (NS-70) → mute 24h/7d (NS-61) → quiet hours → already-done (NS-100)
/// → cooldown (NS-114) → send.**
///
/// Suppression is silent — no shame / streak / FOMO substitute ping.
/// Evening wind-down (NS-66 / NS-97) is independent and is never auto-disabled.
enum MorningPushSuppression {
    /// Analytics event when today's pending morning is cancelled because ritual-done.
    static let suppressedAlreadyDoneEvent = "push_morning_suppressed_already_done"
    /// Analytics event when a morning nudge arrives while the app is foreground.
    static let suppressedForegroundEvent = "push_morning_suppressed_foreground"
    /// Analytics event when a morning nudge is actually presented / delivered.
    static let sentEvent = "push_morning_sent"

    /// Slot marker written into local / remote morning payloads.
    static let morningSlot = "morning"
    /// Category shared with ethical mute actions (NS-61).
    static let morningCategoryId = PushCadenceSettings.categoryId

    /// Local civil day key (`yyyy-MM-dd`) — same calendar as Daily ritual.
    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        WelcomeBackPolicy.dayKey(for: date, calendar: calendar)
    }

    /// True when `daily_open` was recorded for the given local day.
    static func hasDailyOpen(
        on date: Date = .now,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) -> Bool {
        let today = dayKey(for: date, calendar: calendar)
        return WelcomeBackPolicy.lastDailyOpenDay(defaults: defaults) == today
    }

    /// True when 「今日已讀」 is marked for the local day (NS-78).
    static func hasRitualComplete(
        on date: Date = .now,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) -> Bool {
        MorningRitualStore.isComplete(on: date, calendar: calendar, defaults: defaults)
    }

    /// Ritual-done = daily_open today **OR** 「今日已讀」 today.
    static func isRitualDone(
        on date: Date = .now,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) -> Bool {
        hasDailyOpen(on: date, defaults: defaults, calendar: calendar)
            || hasRitualComplete(on: date, defaults: defaults, calendar: calendar)
    }

    /// Whether a notification payload is the morning Daily nudge (not evening / other).
    static func isMorningDailyNudge(userInfo: [AnyHashable: Any], categoryIdentifier: String?) -> Bool {
        if let slot = userInfo["slot"] as? String, slot == morningSlot {
            return true
        }
        if let type = userInfo["type"] as? String, type == "daily_morning" {
            return true
        }
        // Local scheduler uses category + slot; tolerate missing slot only when category matches
        // and surface is not evening.
        if categoryIdentifier == morningCategoryId {
            let surface = userInfo["surface"] as? String
            if surface == "evening_wind_down" { return false }
            let slot = userInfo["slot"] as? String
            if slot == "evening" { return false }
            // Prefer explicit morning; if only category and no evening markers, treat as morning.
            return slot == morningSlot || slot == nil
        }
        return false
    }

    /// Pure decision for foreground presentation (NS-100).
    ///
    /// Returns `true` when the banner should be suppressed (app already active).
    static func shouldSuppressForegroundBanner(
        userInfo: [AnyHashable: Any],
        categoryIdentifier: String?
    ) -> Bool {
        isMorningDailyNudge(userInfo: userInfo, categoryIdentifier: categoryIdentifier)
    }
}
