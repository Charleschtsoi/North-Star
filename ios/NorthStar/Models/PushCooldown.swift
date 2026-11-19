import Foundation
import UserNotifications

/// NS-114 — auto-cooldown after consecutive ignored morning nudges.
///
/// ## Ignore signal (documented)
/// A morning nudge counts as **ignored** when either:
/// 1. The notification is **dismissed** (`UNNotificationDismissActionIdentifier`), or
/// 2. It was **delivered** for a local civil day and that day had **no**
///    `daily_open` / 「今日已讀」 before the next morning send window.
///
/// ## Precedence (send eligibility)
/// Pause (NS-70) → user mute 24h/7d (NS-61) → quiet hours → already-done (NS-100)
/// → **cooldown** → send.
///
/// Cooldown is **not** OS `denied` and does **not** re-fire soft-ask (NS-86).
/// Permission stays granted; evening wind-down (NS-66/97) stays independent.
enum PushCooldownSettings {
    private enum Keys {
        static let ignoreStreak = "northstar.push.morningIgnoreStreak"
        static let cooldownActive = "northstar.push.cooldownActive"
        static let lastDeliveredDay = "northstar.push.lastMorningDeliveredDay"
        static let lastIgnoredDay = "northstar.push.lastMorningIgnoredDay"
        static let lastEngagedDay = "northstar.push.lastMorningEngagedDay"
        static let pendingNotice = "northstar.push.cooldownPendingNotice"
        static let noticeShown = "northstar.push.cooldownNoticeShown"
        static let ignoreThreshold = "northstar.push.ignoreThreshold"
    }

    /// Default consecutive ignores before auto-cooldown (configurable).
    static let defaultIgnoreThreshold = 3

    /// Analytics event names (NS-50 companions; outside coreFunnel).
    static let ignoreStreakEvent = "push_ignore_streak"
    static let cooldownEnteredEvent = "push_cooldown_entered"
    static let cooldownExitedEvent = "push_cooldown_exited"
    static let optOutEvent = "push_opt_out"

    /// One calm notice when entering cooldown (繁中 primary).
    static let cooldownNoticeZh = "提醒先歇一下。你回來時，我們再輕輕接上。"
    static let cooldownNoticeEn = "Reminders will rest for a bit. We'll pick up gently when you're back."

    /// Profile status while cooldown is active (permission still granted).
    static let profileStatusZh = "晨間提醒：暫時休息中"
    static let profileStatusEn = "Morning reminders: resting for now"
    static let resumeCTAZh = "恢復提醒"
    static let resumeCTAEn = "Resume reminders"

    /// Banned guilt / FOMO / streak fragments for cooldown copy (NS-51 / NS-114).
    static let bannedGuiltFragments: [String] = [
        "you missed", "錯過", "斷簽", "streak", "guilt", "shame",
        "再不回來", "破功", "FOMO", "come back or else",
    ]

    // MARK: - Threshold / state

    /// Configurable ignore threshold (default 3). Clamped to ≥1.
    static var ignoreThreshold: Int {
        get {
            let stored = UserDefaults.standard.object(forKey: Keys.ignoreThreshold) as? Int
            let raw = stored ?? defaultIgnoreThreshold
            return max(1, raw)
        }
        set {
            UserDefaults.standard.set(max(1, newValue), forKey: Keys.ignoreThreshold)
        }
    }

    static var morningIgnoreStreak: Int {
        get { max(0, UserDefaults.standard.integer(forKey: Keys.ignoreStreak)) }
        set { UserDefaults.standard.set(max(0, newValue), forKey: Keys.ignoreStreak) }
    }

    static var isInCooldown: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.cooldownActive) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.cooldownActive) }
    }

    static var lastDeliveredDay: String? {
        get { UserDefaults.standard.string(forKey: Keys.lastDeliveredDay) }
        set {
            if let newValue, !newValue.isEmpty {
                UserDefaults.standard.set(newValue, forKey: Keys.lastDeliveredDay)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.lastDeliveredDay)
            }
        }
    }

    static var lastIgnoredDay: String? {
        get { UserDefaults.standard.string(forKey: Keys.lastIgnoredDay) }
        set {
            if let newValue, !newValue.isEmpty {
                UserDefaults.standard.set(newValue, forKey: Keys.lastIgnoredDay)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.lastIgnoredDay)
            }
        }
    }

    static var lastEngagedDay: String? {
        get { UserDefaults.standard.string(forKey: Keys.lastEngagedDay) }
        set {
            if let newValue, !newValue.isEmpty {
                UserDefaults.standard.set(newValue, forKey: Keys.lastEngagedDay)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.lastEngagedDay)
            }
        }
    }

    /// One-shot in-app / lock-screen notice pending after cooldown entry.
    static var pendingCooldownNotice: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.pendingNotice) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.pendingNotice) }
    }

    static var cooldownNoticeShown: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.noticeShown) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.noticeShown) }
    }

    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        MorningPushSuppression.dayKey(for: date, calendar: calendar)
    }

    // MARK: - Pure helpers (testable)

    /// Whether a notification response is a dismiss of a morning Daily nudge.
    static func isMorningDismiss(
        actionIdentifier: String,
        userInfo: [AnyHashable: Any],
        categoryIdentifier: String?
    ) -> Bool {
        guard actionIdentifier == UNNotificationDismissActionIdentifier else { return false }
        return MorningPushSuppression.isMorningDailyNudge(
            userInfo: userInfo,
            categoryIdentifier: categoryIdentifier
        )
    }

    /// True when delivered day had no engagement before the next send window.
    static func shouldCountDeliveredAsIgnored(
        deliveredDay: String?,
        engagedDay: String?,
        nextWindowDay: String
    ) -> Bool {
        guard let deliveredDay, !deliveredDay.isEmpty else { return false }
        // Only evaluate a prior day once we are at / past the next window day.
        guard deliveredDay < nextWindowDay else { return false }
        if let engagedDay, engagedDay == deliveredDay { return false }
        return true
    }

    /// Result of applying one ignore toward the streak.
    struct IgnoreResult: Equatable, Sendable {
        let streak: Int
        let enteredCooldown: Bool
        let alreadyCounted: Bool
    }

    /// Increment streak for `dayKey` once; enter cooldown at threshold.
    @discardableResult
    static func recordIgnore(
        dayKey: String,
        defaults: UserDefaults = .standard,
        threshold: Int? = nil
    ) -> IgnoreResult {
        let limit = max(1, threshold ?? {
            let stored = defaults.object(forKey: Keys.ignoreThreshold) as? Int
            return stored ?? defaultIgnoreThreshold
        }())
        let previousIgnored = defaults.string(forKey: Keys.lastIgnoredDay)
        if previousIgnored == dayKey {
            let streak = max(0, defaults.integer(forKey: Keys.ignoreStreak))
            return IgnoreResult(
                streak: streak,
                enteredCooldown: defaults.bool(forKey: Keys.cooldownActive),
                alreadyCounted: true
            )
        }
        let next = max(0, defaults.integer(forKey: Keys.ignoreStreak)) + 1
        defaults.set(next, forKey: Keys.ignoreStreak)
        defaults.set(dayKey, forKey: Keys.lastIgnoredDay)
        let alreadyActive = defaults.bool(forKey: Keys.cooldownActive)
        var newlyEntered = false
        if !alreadyActive, next >= limit {
            defaults.set(true, forKey: Keys.cooldownActive)
            defaults.set(true, forKey: Keys.pendingNotice)
            newlyEntered = true
        }
        return IgnoreResult(streak: next, enteredCooldown: newlyEntered, alreadyCounted: false)
    }

    /// Reset streak and clear cooldown on meaningful return.
    static func recordMeaningfulOpen(
        dayKey: String,
        reason: MeaningfulOpenReason,
        defaults: UserDefaults = .standard
    ) -> Bool {
        let wasActive = defaults.bool(forKey: Keys.cooldownActive)
        defaults.set(0, forKey: Keys.ignoreStreak)
        defaults.set(dayKey, forKey: Keys.lastEngagedDay)
        defaults.set(false, forKey: Keys.cooldownActive)
        defaults.set(false, forKey: Keys.pendingNotice)
        _ = reason // documented for analytics call sites
        return wasActive
    }

    enum MeaningfulOpenReason: String, Sendable {
        case dailyOpen = "daily_open"
        case profileNotifications = "profile_notifications"
        case masterToggle = "master_toggle"
        case resumeCTA = "resume_cta"
    }

    /// Consume the one-time calm notice (max once per cooldown entry).
    static func consumeCooldownNotice(defaults: UserDefaults = .standard) -> String? {
        guard defaults.bool(forKey: Keys.pendingNotice) else { return nil }
        defaults.set(false, forKey: Keys.pendingNotice)
        defaults.set(true, forKey: Keys.noticeShown)
        return cooldownNoticeZh
    }

    /// Convenience wrappers on the shared defaults.
    @discardableResult
    static func noteMorningDelivered(on date: Date = .now, calendar: Calendar = .current) -> String {
        let key = dayKey(for: date, calendar: calendar)
        lastDeliveredDay = key
        return key
    }

    @discardableResult
    static func noteDismissed(
        on date: Date = .now,
        calendar: Calendar = .current
    ) -> IgnoreResult {
        recordIgnore(dayKey: dayKey(for: date, calendar: calendar))
    }

    /// At next morning eligibility, count a prior delivery without engagement as ignore.
    @discardableResult
    static func evaluateDeliveryIgnoreBeforeNextWindow(
        now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> IgnoreResult? {
        let today = dayKey(for: now, calendar: calendar)
        let delivered = defaults.string(forKey: Keys.lastDeliveredDay)
        let engaged = defaults.string(forKey: Keys.lastEngagedDay)
        guard shouldCountDeliveredAsIgnored(
            deliveredDay: delivered,
            engagedDay: engaged,
            nextWindowDay: today
        ) else { return nil }
        guard let delivered else { return nil }
        return recordIgnore(dayKey: delivered, defaults: defaults)
    }

    @discardableResult
    static func noteMeaningfulOpen(
        reason: MeaningfulOpenReason,
        on date: Date = .now,
        calendar: Calendar = .current
    ) -> Bool {
        recordMeaningfulOpen(
            dayKey: dayKey(for: date, calendar: calendar),
            reason: reason
        )
    }

    /// Whether morning local / remote dispatch should be skipped for cooldown.
    static func shouldSkipMorningSend(
        isInCooldown: Bool? = nil
    ) -> Bool {
        isInCooldown ?? Self.isInCooldown
    }

    /// Copy lint — fail QA if shame phrases appear in user-facing strings.
    static func copyContainsBannedGuilt(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedGuiltFragments.contains { fragment in
            lower.contains(fragment.lowercased())
        }
    }
}
