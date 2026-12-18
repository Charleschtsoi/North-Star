import Foundation

/// Ethical push cadence preferences (NS-61 / NS-87 / NS-128).
///
/// Defaults: 1 morning push/day at 08:00 local, quiet hours 22:00–07:00,
/// evening wind-down opt-in for a second calm push (hard cap 2/day).
/// NS-128: quiet-hours / ritual clock evaluate in stored IANA via
/// ``UserLocalTime`` at send/schedule time (not enrollment snapshot alone).
@MainActor
enum PushCadenceSettings {
    private enum Keys {
        static let eveningWindDown = "northstar.push.eveningWindDown"
        static let eveningHour = "northstar.push.eveningHour"
        static let morningMinutes = "northstar.push.morningReminderMinutes"
        static let quietStart = "northstar.push.quietStartHour"
        static let quietEnd = "northstar.push.quietEndHour"
        static let muteUntil = "northstar.push.muteUntil"
    }

    static let defaultQuietStartHour = 22
    static let defaultQuietEndHour = 7
    /// Default morning ritual clock (NS-34 / NS-87) — 08:00 local.
    static let defaultMorningHour = 8
    static let defaultMorningMinute = 0
    /// Back-compat alias used by older call sites / tests.
    static let morningHour = defaultMorningHour
    /// Default evening wind-down hour when unset (NS-61 / NS-66).
    static let defaultEveningHour = 20
    static let defaultDailyCap = 1
    static let hardDailyCap = 2

    /// Invitation copy for the Profile morning time picker (NS-87).
    static let morningTimeInviteZh = "選一個你真正有空的早晨片刻"
    static let morningTimeInviteEn = "Pick a morning moment you actually have"
    static let morningTimeLabelZh = "晨間提醒時間"
    static let morningTimeLabelEn = "Morning reminder time"
    static let morningQuietHintZh = "此時段落在安靜時段內，已調整到可提醒的時間"
    static let morningQuietHintEn = "That time is inside quiet hours — adjusted to a sendable slot"

    /// Banned guilt / streak fragments for morning-clock UI copy (NS-87).
    static let bannedMorningClockFragments: [String] = [
        "連續", "斷簽", "錯過", "streak", "shame", "guilt", "day X",
    ]

    static let categoryId = "northstar.daily.ethical"
    static let mute24hActionId = "MUTE_24H"
    static let mute7dActionId = "MUTE_7D"
    /// NS-143 — morning 「稍後再看」 same-day calm-window snooze (not mute).
    static let morningSnoozeActionId = "MORNING_SNOOZE"

    /// NS-111 — evening wind-down notification category (open / snooze / skip).
    static let eveningCategoryId = "northstar.daily.evening"
    /// Open the evening card (foreground Daily).
    static let eveningOpenActionId = "EVENING_OPEN"
    /// Snooze once (+30–60 min within quiet-hours bounds).
    static let eveningSnoozeActionId = "EVENING_SNOOZE"
    /// 「今晚略過」 — no further evening nudge that night.
    static let eveningSkipActionId = "EVENING_SKIP"

    static var eveningWindDownEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.eveningWindDown) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.eveningWindDown) }
    }

    /// User-chosen local evening notification hour (NS-66). Default 20:00.
    ///
    /// Restricted to `EveningWindDownLibrary.allowedEveningHours` (19–21).
    static var eveningHour: Int {
        get {
            let stored = UserDefaults.standard.object(forKey: Keys.eveningHour) as? Int
            let hour = stored ?? defaultEveningHour
            if EveningWindDownLibrary.allowedEveningHours.contains(hour) {
                return hour
            }
            return defaultEveningHour
        }
        set {
            let clamped = EveningWindDownLibrary.allowedEveningHours.contains(newValue)
                ? newValue
                : defaultEveningHour
            UserDefaults.standard.set(clamped, forKey: Keys.eveningHour)
        }
    }

    /// Display label for the opted-in evening window, e.g. `20:00`.
    static var eveningWindowLabelZh: String {
        String(format: "%02d:00", eveningHour)
    }

    /// Minutes from local midnight for the morning ritual clock (NS-87).
    ///
    /// Default 08:00. Values that fall inside quiet hours are clamped on set
    /// so scheduling never silently lands in the quiet window.
    static var morningReminderMinutes: Int {
        get {
            let stored = UserDefaults.standard.object(forKey: Keys.morningMinutes) as? Int
            let raw = stored ?? (defaultMorningHour * 60 + defaultMorningMinute)
            let clamped = Self.clampMorningMinutes(raw)
            return clamped.minutes
        }
        set {
            let clamped = Self.clampMorningMinutes(newValue)
            UserDefaults.standard.set(clamped.minutes, forKey: Keys.morningMinutes)
        }
    }

    static var morningSendHour: Int { morningReminderMinutes / 60 }
    static var morningSendMinute: Int { morningReminderMinutes % 60 }

    /// Display label for the morning ritual clock, e.g. `08:00`.
    static var morningWindowLabelZh: String {
        String(format: "%02d:%02d", morningSendHour, morningSendMinute)
    }

    /// API wire format ``HH:MM`` for PATCH /push/preferences.
    static var morningSendTimeAPI: String { morningWindowLabelZh }

    /// Hour bucket for analytics (`push_send_time_set`), e.g. `"08"`.
    static var morningHourBucket: String {
        String(format: "%02d", morningSendHour)
    }

    /// Whether a local clock (hour/minute) sits inside quiet hours.
    static func isMorningTimeInQuietHours(
        hour: Int,
        minute: Int,
        calendar: Calendar = .current,
        startHour: Int? = nil,
        endHour: Int? = nil
    ) -> Bool {
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 1
        comps.day = 15
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        guard let date = calendar.date(from: comps) else { return false }
        return inQuietHours(
            date: date,
            calendar: calendar,
            startHour: startHour,
            endHour: endHour
        )
    }

    /// Clamp minutes-from-midnight outside quiet hours (NS-61 / NS-87).
    ///
    /// - Inside overnight quiet on the morning side → quiet-end ``:00``
    /// - Inside overnight quiet on the evening side → ``(quietStart - 1):00``
    /// - Returns whether a clamp was applied (for inline hint; never silent).
    static func clampMorningMinutes(
        _ minutes: Int,
        quietStart: Int? = nil,
        quietEnd: Int? = nil
    ) -> (minutes: Int, clamped: Bool) {
        let start = quietStart ?? quietHoursStartHour
        let end = quietEnd ?? quietHoursEndHour
        let normalized = ((minutes % (24 * 60)) + (24 * 60)) % (24 * 60)
        let hour = normalized / 60
        let minute = normalized % 60
        guard isMorningTimeInQuietHours(
            hour: hour,
            minute: minute,
            startHour: start,
            endHour: end
        ) else {
            return (normalized, false)
        }
        // Prefer the first allowed morning minute (quiet end).
        if start > end {
            if hour < end || (hour == end && minute == 0) {
                return (end * 60, true)
            }
            // Evening side of overnight quiet (e.g. 22–23) → last pre-quiet hour.
            let edgeHour = (start + 23) % 24
            return (edgeHour * 60, true)
        }
        // Same-day quiet window: park just after it ends.
        return (end * 60, true)
    }

    /// Apply hour/minute, clamping into a sendable slot. Returns whether clamped.
    @discardableResult
    static func setMorningSendTime(hour: Int, minute: Int) -> Bool {
        let raw = max(0, min(23, hour)) * 60 + max(0, min(59, minute))
        let result = clampMorningMinutes(raw)
        UserDefaults.standard.set(result.minutes, forKey: Keys.morningMinutes)
        return result.clamped
    }

    static var quietHoursStartHour: Int {
        get {
            let stored = UserDefaults.standard.object(forKey: Keys.quietStart) as? Int
            return stored ?? defaultQuietStartHour
        }
        set { UserDefaults.standard.set(newValue, forKey: Keys.quietStart) }
    }

    static var quietHoursEndHour: Int {
        get {
            let stored = UserDefaults.standard.object(forKey: Keys.quietEnd) as? Int
            return stored ?? defaultQuietEndHour
        }
        set { UserDefaults.standard.set(newValue, forKey: Keys.quietEnd) }
    }

    /// Local mute expiry; nil means not muted.
    static var muteUntil: Date? {
        get {
            let interval = UserDefaults.standard.double(forKey: Keys.muteUntil)
            guard interval > 0 else { return nil }
            return Date(timeIntervalSince1970: interval)
        }
        set {
            if let newValue {
                UserDefaults.standard.set(newValue.timeIntervalSince1970, forKey: Keys.muteUntil)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.muteUntil)
            }
        }
    }

    static var isMuted: Bool {
        guard let until = muteUntil else { return false }
        return until > Date()
    }

    static func dailyCap(eveningEnabled: Bool = eveningWindDownEnabled) -> Int {
        eveningEnabled ? hardDailyCap : defaultDailyCap
    }

    /// Overnight quiet window (default 22→07): hour ≥ start OR hour < end.
    static func inQuietHours(
        date: Date = Date(),
        calendar: Calendar = .current,
        startHour: Int? = nil,
        endHour: Int? = nil
    ) -> Bool {
        let start = startHour ?? quietHoursStartHour
        let end = endHour ?? quietHoursEndHour
        let hour = calendar.component(.hour, from: date)
        if start == end { return false }
        if start < end {
            return hour >= start && hour < end
        }
        return hour >= start || hour < end
    }

    static func applyMute24h() {
        muteUntil = Date().addingTimeInterval(24 * 60 * 60)
    }

    static func applyMute7d() {
        muteUntil = Date().addingTimeInterval(7 * 24 * 60 * 60)
    }

    static var quietHoursLabelZh: String {
        String(format: "%02d:00–%02d:00", quietHoursStartHour, quietHoursEndHour)
    }
}
