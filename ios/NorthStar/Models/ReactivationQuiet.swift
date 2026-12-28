import Foundation
import UserNotifications

/// NS-153 — 「先安靜一陣子」 after consecutive ignored re-activation touches.
///
/// Complements **NS-114** (morning Daily nudge cooldown). This gate covers
/// **dormant re-activation** outbound only — never morning ritual cadence.
///
/// ## `reactivation_touch` types (distinct from morning Daily nudges)
/// - `jieqi_reinvite` — NS-152 「節氣新氣」 soft invite (push and/or in-app)
/// - `kind_value_restatement` — reserved for one future kind value-restatement
///   (no fear / guilt / discount win-backs)
///
/// ## Ignore signal (documented)
/// A reactivation touch counts as **ignored** when either:
/// 1. The notification / sheet is **dismissed** (``UNNotificationDismissActionIdentifier``
///    or in-app 「稍後」), or
/// 2. It was **delivered / shown** and there was **no** meaningful app open
///    (``daily_open`` / 「今日已讀」) within **48 hours** of send.
///
/// ## Precedence (outbound)
/// Pause (NS-70) → user mute (NS-61) → **`reactivation_quiet`** → 節氣 / other
/// reactivation eligibility → NS-114 morning cooldown (morning ritual only).
///
/// Quiet is **not** OS `denied` and does **not** escalate urgency, discounts,
/// or guilt copy. Exit only on the user's own meaningful return — no backlog blast.
enum ReactivationQuietSettings {
    private enum Keys {
        static let ignoreStreak = "northstar.reactivation.ignoreStreak"
        static let quietActive = "northstar.reactivation.quietActive"
        static let lastTouchId = "northstar.reactivation.lastTouchId"
        static let lastSentAt = "northstar.reactivation.lastSentAt"
        static let lastIgnoredTouchId = "northstar.reactivation.lastIgnoredTouchId"
        static let lastEngagedAt = "northstar.reactivation.lastEngagedAt"
        static let pendingNotice = "northstar.reactivation.pendingNotice"
        static let noticeShown = "northstar.reactivation.noticeShown"
        static let ignoreThreshold = "northstar.reactivation.ignoreThreshold"
    }

    /// Default consecutive ignored reactivation touches before quiet (M=2).
    static let defaultIgnoreThreshold = 2

    /// Hours after send with no open → count as ignore.
    static let ignoreWindowHours = 48

    /// Analytics event names (NS-50 companions; outside coreFunnel).
    static let ignoreCountEvent = "reactivation_ignore_count"
    static let quietEnteredEvent = "reactivation_quiet_entered"
    static let quietExitedEvent = "reactivation_quiet_exited"
    static let optOutEvent = "push_opt_out"

    /// One calm notice when quiet begins (max once per entry).
    static let quietNoticeZh = "我們先安靜一陣子。你想回來時，今日指引都在。"
    static let quietNoticeEn = "We'll stay quiet for a while. Today's guidance will be here when you return."

    /// Profile soft line while quiet (agency, not guilt).
    static let profileStatusZh = "再啟通知：等你回來再說"
    static let profileStatusEn = "Seasonal reminders: waiting until you return"
    static let resumeCTAZh = "恢復季節提醒"
    static let resumeCTAEn = "Resume seasonal reminders"

    /// Banned guilt / FOMO / urgency fragments (NS-51 / NS-153).
    static let bannedGuiltFragments: [String] = [
        "you missed", "錯過", "斷簽", "streak", "guilt", "shame",
        "再不回來", "破功", "FOMO", "come back or else", "last chance",
        "最後機會", "折扣", "discount", "uninstall", "abandoned",
        "你已離開", "destiny", "注定",
    ]

    // MARK: - Touch types

    /// Distinct reactivation outbound kinds (never morning Daily nudges).
    enum TouchType: String, CaseIterable, Sendable {
        case jieqiReinvite = "jieqi_reinvite"
        /// Reserved for one future kind value-restatement — do not invent fear win-backs.
        case kindValueRestatement = "kind_value_restatement"

        var isImplemented: Bool {
            switch self {
            case .jieqiReinvite: return true
            case .kindValueRestatement: return false
            }
        }
    }

    // MARK: - Threshold / state

    /// Configurable ignore threshold (default 2). Clamped to ≥1.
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

    static var ignoreStreak: Int {
        get { max(0, UserDefaults.standard.integer(forKey: Keys.ignoreStreak)) }
        set { UserDefaults.standard.set(max(0, newValue), forKey: Keys.ignoreStreak) }
    }

    static var isQuiet: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.quietActive) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.quietActive) }
    }

    /// Alias matching acceptance `reactivation_quiet_active`.
    static var reactivationQuietActive: Bool {
        get { isQuiet }
        set { isQuiet = newValue }
    }

    static var pendingQuietNotice: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.pendingNotice) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.pendingNotice) }
    }

    static var quietNoticeShown: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.noticeShown) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.noticeShown) }
    }

    // MARK: - Pure helpers (testable)

    /// Whether a notification response is a dismiss of a reactivation touch.
    static func isReactivationDismiss(
        actionIdentifier: String,
        userInfo: [AnyHashable: Any],
        categoryIdentifier: String?
    ) -> Bool {
        guard actionIdentifier == UNNotificationDismissActionIdentifier else { return false }
        return isReactivationTouch(userInfo: userInfo, categoryIdentifier: categoryIdentifier)
    }

    /// Payload is a reactivation touch (not morning Daily / evening).
    static func isReactivationTouch(
        userInfo: [AnyHashable: Any],
        categoryIdentifier: String? = nil
    ) -> Bool {
        _ = categoryIdentifier
        if let slot = userInfo["slot"] as? String,
           TouchType(rawValue: slot) != nil {
            return true
        }
        if let type = userInfo["type"] as? String,
           TouchType(rawValue: type) != nil {
            return true
        }
        return false
    }

    /// Parse touch type from payload (defaults to jieqi when markers match).
    static func touchType(from userInfo: [AnyHashable: Any]) -> TouchType? {
        if let slot = userInfo["slot"] as? String, let t = TouchType(rawValue: slot) {
            return t
        }
        if let type = userInfo["type"] as? String, let t = TouchType(rawValue: type) {
            return t
        }
        return nil
    }

    /// True when a prior send had no engagement within the ignore window.
    static func shouldCountDeliveredAsIgnored(
        sentAt: Date?,
        engagedAt: Date?,
        now: Date,
        windowHours: Int = ignoreWindowHours
    ) -> Bool {
        guard let sentAt else { return false }
        let window = TimeInterval(max(1, windowHours) * 3600)
        guard now.timeIntervalSince(sentAt) >= window else { return false }
        if let engagedAt, engagedAt >= sentAt {
            return false
        }
        return true
    }

    /// Result of applying one ignore toward the streak.
    struct IgnoreResult: Equatable, Sendable {
        let streak: Int
        let enteredQuiet: Bool
        let alreadyCounted: Bool
    }

    /// Increment streak once per touch id; enter quiet at threshold.
    @discardableResult
    static func recordIgnore(
        touchId: String,
        defaults: UserDefaults = .standard,
        threshold: Int? = nil
    ) -> IgnoreResult {
        let limit = max(1, threshold ?? {
            let stored = defaults.object(forKey: Keys.ignoreThreshold) as? Int
            return stored ?? defaultIgnoreThreshold
        }())
        let previous = defaults.string(forKey: Keys.lastIgnoredTouchId)
        if previous == touchId {
            let streak = max(0, defaults.integer(forKey: Keys.ignoreStreak))
            return IgnoreResult(
                streak: streak,
                enteredQuiet: defaults.bool(forKey: Keys.quietActive),
                alreadyCounted: true
            )
        }
        let next = max(0, defaults.integer(forKey: Keys.ignoreStreak)) + 1
        defaults.set(next, forKey: Keys.ignoreStreak)
        defaults.set(touchId, forKey: Keys.lastIgnoredTouchId)
        let alreadyActive = defaults.bool(forKey: Keys.quietActive)
        var newlyEntered = false
        if !alreadyActive, next >= limit {
            defaults.set(true, forKey: Keys.quietActive)
            defaults.set(true, forKey: Keys.pendingNotice)
            newlyEntered = true
        }
        return IgnoreResult(streak: next, enteredQuiet: newlyEntered, alreadyCounted: false)
    }

    /// Reset streak and clear quiet on meaningful return (no backlog blast).
    @discardableResult
    static func recordMeaningfulOpen(
        reason: MeaningfulOpenReason,
        at date: Date = .now,
        defaults: UserDefaults = .standard
    ) -> Bool {
        let wasActive = defaults.bool(forKey: Keys.quietActive)
        defaults.set(0, forKey: Keys.ignoreStreak)
        defaults.set(date.timeIntervalSince1970, forKey: Keys.lastEngagedAt)
        defaults.set(false, forKey: Keys.quietActive)
        defaults.set(false, forKey: Keys.pendingNotice)
        // Clear last send so a prior invite cannot re-count as ignore after return.
        defaults.removeObject(forKey: Keys.lastSentAt)
        defaults.removeObject(forKey: Keys.lastTouchId)
        _ = reason
        return wasActive
    }

    enum MeaningfulOpenReason: String, Sendable {
        case dailyOpen = "daily_open"
        case ritualDone = "ritual_done"
        case resumeCTA = "resume_cta"
        case profileNotifications = "profile_notifications"
    }

    /// Note an outbound reactivation send (push or in-app) for the 48h ignore window.
    static func noteSent(
        touchId: String,
        type: TouchType = .jieqiReinvite,
        at date: Date = .now,
        defaults: UserDefaults = .standard
    ) {
        _ = type
        defaults.set(touchId, forKey: Keys.lastTouchId)
        defaults.set(date.timeIntervalSince1970, forKey: Keys.lastSentAt)
    }

    /// At next eligibility check, count a prior send without open within 48h as ignore.
    @discardableResult
    static func evaluateDeliveryIgnore(
        now: Date = .now,
        defaults: UserDefaults = .standard,
        windowHours: Int = ignoreWindowHours
    ) -> IgnoreResult? {
        let sentRaw = defaults.object(forKey: Keys.lastSentAt) as? Double
        let sentAt = sentRaw.map { Date(timeIntervalSince1970: $0) }
        let engagedRaw = defaults.object(forKey: Keys.lastEngagedAt) as? Double
        let engagedAt = engagedRaw.map { Date(timeIntervalSince1970: $0) }
        guard shouldCountDeliveredAsIgnored(
            sentAt: sentAt,
            engagedAt: engagedAt,
            now: now,
            windowHours: windowHours
        ) else { return nil }
        guard let touchId = defaults.string(forKey: Keys.lastTouchId), !touchId.isEmpty else {
            return nil
        }
        // Clear send marker so we only count once.
        defaults.removeObject(forKey: Keys.lastSentAt)
        return recordIgnore(touchId: touchId, defaults: defaults)
    }

    /// Consume the one-time calm notice (max once per quiet entry).
    static func consumeQuietNotice(defaults: UserDefaults = .standard) -> String? {
        guard defaults.bool(forKey: Keys.pendingNotice) else { return nil }
        defaults.set(false, forKey: Keys.pendingNotice)
        defaults.set(true, forKey: Keys.noticeShown)
        return quietNoticeZh
    }

    /// Whether 節氣 / dormant reactivation outbound should be skipped.
    static func shouldSkipReactivationOutbound(
        isQuiet: Bool? = nil
    ) -> Bool {
        isQuiet ?? Self.isQuiet
    }

    /// Copy lint — fail QA if shame / urgency phrases appear.
    static func copyContainsBannedGuilt(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedGuiltFragments.contains { fragment in
            lower.contains(fragment.lowercased())
        }
    }
}
