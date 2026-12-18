import Foundation

/// NS-143 — morning push 「稍後再看」 same-day calm-window snooze.
///
/// User-initiated defer from the morning guidance notification (or matching
/// in-app control after open-from-push). Finite: **one** snooze per ritual
/// local day; second ignore falls through to NS-114 cooldown. Complements
/// NS-61 mute, NS-70 Pause, NS-100 already-done, and NS-114 auto-cooldown —
/// this path is agency timing, not mute guilt.
enum MorningSnoozeCopy {
    /// Notification + in-app action (繁體中文).
    static let actionZh = "稍後再看"
    /// Notification + in-app action (English).
    static let actionEn = "Later today"
    /// Soft in-app / Settings secondary line (繁中).
    static let remindLaterZh = "等一下再提醒我"
    /// Soft in-app / Settings secondary line (EN).
    static let remindLaterEn = "Remind me a little later"
    /// Profile notification prefs explanation (繁中).
    static let settingsNoteZh = "忙的時候可點「稍後再看」，會在下一個安靜空檔再提醒一次——不會關掉通知。"
    /// Profile notification prefs explanation (EN).
    static let settingsNoteEn =
        "Busy? Tap “Later today” to reschedule once to the next calm window — notifications stay on."

    struct Resolved: Equatable, Sendable {
        let action: String
        let remindLater: String
        let settingsNote: String
    }

    static func resolve(language: AppPreferencesStore.Language) -> Resolved {
        switch language {
        case .en:
            return Resolved(
                action: actionEn,
                remindLater: remindLaterEn,
                settingsNote: settingsNoteEn
            )
        case .zhHant:
            return Resolved(
                action: actionZh,
                remindLater: remindLaterZh,
                settingsNote: settingsNoteZh
            )
        }
    }
}

/// Tiny same-day snooze state machine (NS-143).
///
/// States: `none` → `snoozed` → `delivered` | `suppressed`.
/// At most one snooze reschedule per ritual local day (`YYYY-MM-DD` IANA).
enum MorningSnoozeStore {
    /// Finite state for the ritual day.
    enum State: String, Equatable, Sendable {
        case none
        case snoozed
        case delivered
        case suppressed
    }

    private static let snoozedPrefix = "northstar.push.morningSnoozed."
    private static let deliveredPrefix = "northstar.push.morningSnoozeDelivered."
    private static let suppressedPrefix = "northstar.push.morningSnoozeSuppressed."
    private static let firePrefix = "northstar.push.morningSnoozeFire."

    /// Analytics names (NS-50; outside `coreFunnel`).
    static let tappedAnalyticsName = "push_snooze_tapped"
    static let deliveredAnalyticsName = "push_snooze_delivered"

    /// Default deferral offset (+45 min; within a calm 30–60 band).
    static let defaultOffsetMinutes = 45

    /// Forbidden FOMO / guilt fragments (AC + ethical charter).
    static let bannedUIFragments: [String] = [
        "錯過",
        "再不看就",
        "再不看",
        "趕緊",
        "最後機會",
        "streak",
        "斷簽",
        "你忽略了命運",
        "delayed your destiny",
        "FOMO",
        "missed fate",
    ]

    /// Ritual local day key — prefers stored IANA (NS-128), else calendar.
    static func dayKey(
        for date: Date = .now,
        calendar: Calendar? = nil,
        defaults: UserDefaults = .standard
    ) -> String {
        if let calendar {
            let comps = calendar.dateComponents([.year, .month, .day], from: date)
            let y = comps.year ?? 1970
            let m = comps.month ?? 1
            let d = comps.day ?? 1
            return String(format: "%04d-%02d-%02d", y, m, d)
        }
        let iana = UserLocalTime.storedIANA(defaults: defaults) ?? TimeZone.current.identifier
        let tz = TimeZone(identifier: iana) ?? .current
        return UserLocalTime.ritualLocalDate(for: date, timeZone: tz)
    }

    // MARK: - State

    static func state(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> State {
        if defaults.bool(forKey: suppressedPrefix + dayKey) { return .suppressed }
        if defaults.bool(forKey: deliveredPrefix + dayKey) { return .delivered }
        if defaults.bool(forKey: snoozedPrefix + dayKey) { return .snoozed }
        return .none
    }

    static func state(
        on date: Date = .now,
        calendar: Calendar? = nil,
        defaults: UserDefaults = .standard
    ) -> State {
        state(dayKey: dayKey(for: date, calendar: calendar, defaults: defaults), defaults: defaults)
    }

    static func hasSnoozed(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        let s = state(dayKey: dayKey, defaults: defaults)
        return s == .snoozed || s == .delivered
    }

    static func hasSnoozed(
        on date: Date = .now,
        calendar: Calendar? = nil,
        defaults: UserDefaults = .standard
    ) -> Bool {
        hasSnoozed(
            dayKey: dayKey(for: date, calendar: calendar, defaults: defaults),
            defaults: defaults
        )
    }

    /// One snooze max per ritual day. Returns `false` if already used / suppressed.
    @discardableResult
    static func markSnoozed(
        on date: Date = .now,
        calendar: Calendar? = nil,
        defaults: UserDefaults = .standard,
        fireDate: Date? = nil
    ) -> Bool {
        let key = dayKey(for: date, calendar: calendar, defaults: defaults)
        guard state(dayKey: key, defaults: defaults) == .none else { return false }
        defaults.set(true, forKey: snoozedPrefix + key)
        if let fireDate {
            defaults.set(fireDate.timeIntervalSince1970, forKey: firePrefix + key)
        }
        return true
    }

    /// Mark the snoozed follow-up as delivered (analytics + state).
    @discardableResult
    static func markDelivered(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        guard hasSnoozed(dayKey: dayKey, defaults: defaults) else { return false }
        if defaults.bool(forKey: deliveredPrefix + dayKey) { return true }
        defaults.set(true, forKey: deliveredPrefix + dayKey)
        return true
    }

    /// Ritual already done — snooze hidden / no-op (NS-100 / NS-78).
    @discardableResult
    static func markSuppressed(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.set(true, forKey: suppressedPrefix + dayKey)
        return true
    }

    /// Whether the snooze control may be offered (notif action or in-app).
    ///
    /// “Already completed” for NS-143 means 「今日已讀」 (NS-78). Mere
    /// `daily_open` still allows an in-app 「稍後再看」 after open-from-push
    /// so a busy glance can defer a same-day follow-up without mute guilt.
    static func isAvailable(
        on date: Date = .now,
        calendar: Calendar? = nil,
        defaults: UserDefaults = .standard,
        ritualDone: Bool? = nil
    ) -> Bool {
        let key = dayKey(for: date, calendar: calendar, defaults: defaults)
        if state(dayKey: key, defaults: defaults) != .none { return false }
        let done = ritualDone ?? MorningRitualStore.isComplete(
            on: date,
            calendar: calendar ?? .current,
            defaults: defaults
        )
        if done { return false }
        return true
    }

    // MARK: - Calm window math

    /// Next calm fire: `max(now + defaultOffset, quietHoursEnd, ritualClock)`.
    ///
    /// Evaluated in `timezone_iana`. Same ritual local day only — never inside
    /// quiet hours, never overnight breakthrough. Returns `nil` when unavailable.
    static func calmWindowFireDate(
        from now: Date = .now,
        iana: String? = nil,
        defaults: UserDefaults = .standard,
        offsetMinutes: Int = defaultOffsetMinutes,
        ritualHour: Int? = nil,
        ritualMinute: Int? = nil,
        quietStartHour: Int? = nil,
        quietEndHour: Int? = nil,
        ritualDone: Bool? = nil
    ) -> Date? {
        let zoneId = iana
            ?? UserLocalTime.storedIANA(defaults: defaults)
            ?? TimeZone.current.identifier
        let resolved = UserLocalTime.resolve(zoneId)
        let cal = UserLocalTime.calendar(iana: resolved.iana)
        let key = dayKey(for: now, calendar: cal, defaults: defaults)

        guard isAvailable(
            on: now,
            calendar: cal,
            defaults: defaults,
            ritualDone: ritualDone
        ) else { return nil }

        let delay = max(30, min(60, offsetMinutes))
        guard let offsetTarget = cal.date(byAdding: .minute, value: delay, to: now)
        else { return nil }

        let quietEnd = UserLocalTime.nextQuietHoursOpen(
            after: now,
            iana: resolved.iana,
            startHour: quietStartHour,
            endHour: quietEndHour,
            defaults: defaults
        )
        // Only use quiet-end when it stays on the same ritual day.
        let quietCandidate: Date? = {
            let qKey = dayKey(for: quietEnd, calendar: cal, defaults: defaults)
            return qKey == key ? quietEnd : nil
        }()

        let hour = ritualHour ?? PushCadenceSettings.morningSendHour
        let minute = ritualMinute ?? PushCadenceSettings.morningSendMinute
        var ritualComps = cal.dateComponents([.year, .month, .day], from: now)
        ritualComps.hour = hour
        ritualComps.minute = minute
        ritualComps.second = 0
        let ritualClock = cal.date(from: ritualComps)

        var candidates: [Date] = [offsetTarget]
        if let quietCandidate { candidates.append(quietCandidate) }
        if let ritualClock, ritualClock > now {
            candidates.append(ritualClock)
        }

        guard var fire = candidates.max() else { return nil }

        // Same ritual day only — never overnight breakthrough.
        if dayKey(for: fire, calendar: cal, defaults: defaults) != key {
            return nil
        }

        // Never land inside quiet hours — bump to quiet-end same day when possible.
        if UserLocalTime.isInQuietHours(
            date: fire,
            iana: resolved.iana,
            startHour: quietStartHour,
            endHour: quietEndHour,
            defaults: defaults
        ) {
            let open = UserLocalTime.nextQuietHoursOpen(
                after: fire,
                iana: resolved.iana,
                startHour: quietStartHour,
                endHour: quietEndHour,
                defaults: defaults
            )
            if dayKey(for: open, calendar: cal, defaults: defaults) != key {
                return nil
            }
            fire = open
        }

        // Must be strictly after now.
        guard fire > now else { return nil }
        if dayKey(for: fire, calendar: cal, defaults: defaults) != key {
            return nil
        }
        return fire
    }

    /// True when copy contains banned FOMO / guilt fragments.
    static func containsBannedLanguage(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return bannedUIFragments.contains { fragment in
            text.contains(fragment) || lowered.contains(fragment.lowercased())
        }
    }

    /// Payload marker for snooze follow-up (NS-101 body still via builder).
    static let userInfoSnoozeKey = "morning_snooze"
    static let userInfoSnoozeValue = "1"

    static func isSnoozePayload(userInfo: [AnyHashable: Any]) -> Bool {
        if let flag = userInfo[userInfoSnoozeKey] as? String, flag == userInfoSnoozeValue {
            return true
        }
        if let flag = userInfo[userInfoSnoozeKey] as? Int, flag == 1 {
            return true
        }
        return false
    }
}
