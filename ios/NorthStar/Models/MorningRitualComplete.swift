import Foundation

/// NS-78 — finite morning 「今日已讀」 ritual complete state.
///
/// Local-day scoped; resets after midnight. Celebrates closure — never streaks,
/// day counts, or shame for skipping yesterday.
enum MorningRitualCompleteCopy {
    /// Done banner primary (繁體中文).
    static let doneZh = "今日指引已收到。去過你的一天吧。"
    /// Done banner secondary (English).
    static let doneEn = "Today's guidance is with you. Go live the day."
    /// Explicit complete control before done (繁中).
    static let explicitCTAZh = "今日已讀"
    /// Explicit complete control before done (EN).
    static let explicitCTAEn = "Mark today's guidance read"
    /// Optional check-in phrasing that also completes the ritual (繁中).
    static let checkInCTAZh = "收下今天這一句"
    /// Quiet secondary nudge — max one after complete (繁中).
    static let secondaryNudgeZh = "想再看一眼今日一識？"
    /// Quiet secondary nudge (EN).
    static let secondaryNudgeEn = "One quiet glance at today's lesson?"
}

/// Minimal morning-complete condition (NS-78 acceptance).
///
/// Requires identity visible + primary insight seen, plus either an optional
/// check-in tap **or** the explicit 「今日已讀」 control.
struct MorningRitualCompleteCondition: Equatable, Sendable {
    var identityVisible: Bool
    var primaryInsightSeen: Bool
    var usedCheckIn: Bool
    var usedExplicitDone: Bool

    /// True when the user may mark the ritual complete.
    var canComplete: Bool {
        identityVisible && primaryInsightSeen && (usedCheckIn || usedExplicitDone)
    }

    /// Whether skim prerequisites are met (identity + headline insight).
    var skimReady: Bool {
        identityVisible && primaryInsightSeen
    }

    static let empty = MorningRitualCompleteCondition(
        identityVisible: false,
        primaryInsightSeen: false,
        usedCheckIn: false,
        usedExplicitDone: false
    )
}

/// Day-keyed UserDefaults store for morning ritual completion (NS-78).
///
/// Works offline with the NS-73/74 Daily content path — no network required.
/// NS-138 — App Group mirrors the complete flag so WidgetKit App Intent and
/// in-app 「今日已讀」 share one source of truth (`WidgetMarkReceived`).
enum MorningRitualStore {
    private static let completePrefix = "northstar.morningRitual.complete."
    private static let sessionStartPrefix = "northstar.morningRitual.sessionStart."
    private static let analyticsFiredPrefix = "northstar.morningRitual.analyticsFired."

    /// Analytics event name (ties to NS-50; outside `coreFunnel`).
    static let analyticsEventName = "morning_ritual_complete"

    /// Forbidden UI tokens — streak / shame / broken-flame (AC + ethical charter).
    static let bannedUIFragments: [String] = [
        "連續回來",
        "斷簽",
        "破功",
        "day X",
        "Day X",
        "streak",
        "broken-flame",
        "火焰",
    ]

    /// App Group suite shared with the widget extension (NS-138).
    private static var appGroupDefaults: UserDefaults? {
        UserDefaults(suiteName: WidgetDailyStore.appGroupID)
    }

    /// Local calendar day key `yyyy-MM-dd` (aligns with NS-74 date refresh).
    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 0
        let m = comps.month ?? 0
        let d = comps.day ?? 0
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    /// Whether the morning ritual is complete for `dayKey`.
    ///
    /// Reads the injected suite first, then the App Group SoT so a widget
    /// 「今日已收」 is visible in-app without disagreement (NS-138).
    static func isComplete(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        if defaults.bool(forKey: completePrefix + dayKey) {
            return true
        }
        if let shared = appGroupDefaults,
           !isSameSuite(defaults, shared),
           shared.bool(forKey: completePrefix + dayKey) {
            return true
        }
        return false
    }

    private static func isSameSuite(_ a: UserDefaults, _ b: UserDefaults) -> Bool {
        // Pointer equality is enough for suite instances created the same way.
        a === b
    }

    /// Convenience: complete for the caller's local calendar day.
    static func isComplete(
        on date: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Bool {
        isComplete(dayKey: dayKey(for: date, calendar: calendar), defaults: defaults)
    }

    /// Record session start once per local day (for `duration_sec` analytics).
    static func markSessionStarted(
        on date: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) {
        let key = sessionStartPrefix + dayKey(for: date, calendar: calendar)
        if defaults.object(forKey: key) == nil {
            defaults.set(date.timeIntervalSince1970, forKey: key)
        }
    }

    /// Seconds since session start for this day (0 if unknown).
    static func durationSeconds(
        on date: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Int {
        let key = sessionStartPrefix + dayKey(for: date, calendar: calendar)
        let start = defaults.double(forKey: key)
        guard start > 0 else { return 0 }
        return max(0, Int(date.timeIntervalSince1970 - start))
    }

    /// Persist complete for the local day. Idempotent.
    ///
    /// Also mirrors into ``DailyCheckInStore`` so legacy check-in readers stay aligned,
    /// without exposing streak chrome (NS-78 bans streak UI). Mirrors the complete
    /// flag into the App Group suite so the widget SoT stays aligned (NS-138).
    @discardableResult
    static func markComplete(
        condition: MorningRitualCompleteCondition,
        on date: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Bool {
        guard condition.canComplete else { return false }
        let key = dayKey(for: date, calendar: calendar)
        if isComplete(dayKey: key, defaults: defaults) {
            // Still ensure App Group mirror is set (widget may have marked first).
            mirrorCompleteToAppGroup(dayKey: key)
            return true
        }
        defaults.set(true, forKey: completePrefix + key)
        mirrorCompleteToAppGroup(dayKey: key)
        // Keep day-scoped check-in flag in sync for offline readers; ignore streak return.
        _ = DailyCheckInStore.checkIn(on: date)
        return true
    }

    /// NS-138 — adopt a widget (or other App Group) mark into local defaults without
    /// re-checking skim conditions. Idempotent; returns whether newly recorded locally.
    @discardableResult
    static func adoptSharedReceived(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        let storageKey = completePrefix + dayKey
        if defaults.bool(forKey: storageKey) {
            return false
        }
        guard let shared = appGroupDefaults, shared.bool(forKey: storageKey) else {
            return false
        }
        defaults.set(true, forKey: storageKey)
        return true
    }

    private static func mirrorCompleteToAppGroup(dayKey: String) {
        appGroupDefaults?.set(true, forKey: completePrefix + dayKey)
    }

    /// Whether analytics for this day have already been emitted (fire once).
    static func shouldFireAnalytics(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        !defaults.bool(forKey: analyticsFiredPrefix + dayKey)
    }

    static func markAnalyticsFired(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) {
        defaults.set(true, forKey: analyticsFiredPrefix + dayKey)
    }

    /// Evaluate whether `condition` satisfies the NS-78 minimal complete rule.
    static func evaluate(_ condition: MorningRitualCompleteCondition) -> Bool {
        condition.canComplete
    }
}
