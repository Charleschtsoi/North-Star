import Foundation

/// Finite evening 「今晚已收」 wind-down close (NS-111).
///
/// Local-calendar-night scoped beside NS-66 preferences. Completing tonight’s
/// reflection (save note **or** explicit 「收起今晚」) swaps the open card for a
/// calm glance — never a streak, missed-night counter, or guilt chrome.
enum EveningCompleteCopy {
    /// Complete glance title (繁體中文).
    static let titleZh = "今晚已收"
    /// Complete glance title (English).
    static let titleEn = "Tonight’s put away"
    /// Soft agency line under the glance (繁中).
    static let softZh = "今晚的收心已放下。需要時再打開。"
    /// Soft agency line (EN).
    static let softEn = "Tonight’s wind-down is put away. Open again only if you want."
    /// Explicit close without journaling (繁中).
    static let closeCTAZh = "收起今晚"
    /// Explicit close (EN).
    static let closeCTAEn = "Put tonight away"
    /// Optional expand back to the card (繁中).
    static let expandCTAZh = "再看一眼"
    /// Optional expand (EN).
    static let expandCTAEn = "Glance again"
    /// Notification snooze action (繁中).
    static let snoozeActionZh = "稍後"
    /// Notification snooze action (EN).
    static let snoozeActionEn = "Later"
    /// Notification skip action (繁中).
    static let skipActionZh = "今晚略過"
    /// Notification skip action (EN).
    static let skipActionEn = "Skip tonight"

    struct Resolved: Equatable, Sendable {
        let title: String
        let soft: String
        let closeCTA: String
        let expandCTA: String
    }

    static func resolve(language: AppPreferencesStore.Language) -> Resolved {
        switch language {
        case .en:
            return Resolved(
                title: titleEn,
                soft: softEn,
                closeCTA: closeCTAEn,
                expandCTA: expandCTAEn
            )
        case .zhHant:
            return Resolved(
                title: titleZh,
                soft: softZh,
                closeCTA: closeCTAZh,
                expandCTA: expandCTAZh
            )
        }
    }
}

/// Day-keyed UserDefaults store for evening complete / snooze / skip (NS-111).
///
/// Works offline with the NS-66 card path — no network required. Next night is
/// always a fresh single card; multi-night history is never surfaced here.
enum EveningCompleteStore {
    private static let completePrefix = "northstar.evening.complete."
    private static let skippedPrefix = "northstar.evening.skipped."
    private static let snoozedPrefix = "northstar.evening.snoozed."
    private static let takeawayPrefix = "northstar.evening.takeaway."

    /// Analytics names (NS-50; outside `coreFunnel`).
    static let completeAnalyticsName = "evening_complete"
    static let snoozeAnalyticsName = "evening_snooze"
    static let skipAnalyticsName = "evening_skip"
    static let reopenGlanceAnalyticsName = "evening_reopen_glance"

    /// Default snooze delay (+45 min; within 30–60 AC band).
    static let snoozeMinutes = 45

    /// Forbidden UI / copy fragments (AC + ethical charter).
    static let bannedUIFragments: [String] = [
        "streak broken",
        "streak",
        "斷簽",
        "破功",
        "連續",
        "bad night",
        "錯過今晚",
        "missed night",
        "missed-night",
        "skipped nights",
        "略過了幾晚",
        "失眠",
        "睡不好",
        "大凶",
    ]

    /// Local calendar day key `yyyy-MM-dd` (aligns with NS-66 / NS-78).
    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        EveningWindDownLibrary.dayKey(for: date, calendar: calendar)
    }

    // MARK: - Complete

    static func isComplete(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.bool(forKey: completePrefix + dayKey)
    }

    static func isComplete(
        on date: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Bool {
        isComplete(dayKey: dayKey(for: date, calendar: calendar), defaults: defaults)
    }

    /// Persist complete for the local night. Idempotent. Journal optional.
    @discardableResult
    static func markComplete(
        on date: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Bool {
        let key = dayKey(for: date, calendar: calendar)
        if isComplete(dayKey: key, defaults: defaults) {
            return true
        }
        defaults.set(true, forKey: completePrefix + key)
        return true
    }

    // MARK: - Skip / snooze (notification exits)

    static func isSkipped(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.bool(forKey: skippedPrefix + dayKey)
    }

    static func isSkipped(
        on date: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Bool {
        isSkipped(dayKey: dayKey(for: date, calendar: calendar), defaults: defaults)
    }

    /// Quiet skip — cancels further evening nudges; no guilt chrome.
    @discardableResult
    static func markSkipped(
        on date: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Bool {
        let key = dayKey(for: date, calendar: calendar)
        defaults.set(true, forKey: skippedPrefix + key)
        return true
    }

    static func hasSnoozed(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.bool(forKey: snoozedPrefix + dayKey)
    }

    static func hasSnoozed(
        on date: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Bool {
        hasSnoozed(dayKey: dayKey(for: date, calendar: calendar), defaults: defaults)
    }

    /// One snooze max per local night.
    @discardableResult
    static func markSnoozed(
        on date: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Bool {
        let key = dayKey(for: date, calendar: calendar)
        if hasSnoozed(dayKey: key, defaults: defaults) {
            return false
        }
        defaults.set(true, forKey: snoozedPrefix + key)
        return true
    }

    // MARK: - Glance

    /// Whether the 「今晚已收」 glance should replace the open evening card.
    static func shouldPresentGlance(
        eveningEnabled: Bool,
        ritualCompleteForNight: Bool,
        userExpanded: Bool
    ) -> Bool {
        guard eveningEnabled else { return false }
        guard ritualCompleteForNight else { return false }
        guard !userExpanded else { return false }
        return true
    }

    /// Cache tonight’s dual-sentence takeaway for offline re-open glance.
    static func cacheTakeaway(
        _ takeaway: String,
        dayKey: String,
        defaults: UserDefaults = .standard
    ) {
        let trimmed = takeaway.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        defaults.set(trimmed, forKey: takeawayPrefix + dayKey)
    }

    static func cachedTakeaway(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> String? {
        guard let raw = defaults.string(forKey: takeawayPrefix + dayKey) else {
            return nil
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static func resolveTakeaway(
        liveSentence: String?,
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> String {
        let live = (liveSentence ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !live.isEmpty {
            cacheTakeaway(live, dayKey: dayKey, defaults: defaults)
            return live
        }
        return cachedTakeaway(dayKey: dayKey, defaults: defaults) ?? ""
    }

    // MARK: - Scheduling helpers

    /// Whether an evening local notification may still fire tonight.
    ///
    /// Complements ``EveningWindDownLibrary.mayScheduleLocalNotification`` —
    /// also blocks after complete / skip, and while Pause is on.
    static func mayDeliverEveningNudge(
        date: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard,
        eveningEnabled: Bool = PushCadenceSettings.eveningWindDownEnabled,
        isPaused: Bool = GuidancePauseSettings.isPaused
    ) -> Bool {
        guard eveningEnabled else { return false }
        guard !isPaused else { return false }
        let key = dayKey(for: date, calendar: calendar)
        if isComplete(dayKey: key, defaults: defaults) { return false }
        if isSkipped(dayKey: key, defaults: defaults) { return false }
        return true
    }

    /// Compute a single snooze fire date (+`snoozeMinutes`), clamped outside quiet hours.
    ///
    /// Returns `nil` when snooze already used, evening is complete/skipped, or
    /// no sendable slot remains before quiet hours tonight.
    static func snoozeFireDate(
        from now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard,
        snoozeMinutes: Int = snoozeMinutes
    ) -> Date? {
        let key = dayKey(for: now, calendar: calendar)
        guard !hasSnoozed(dayKey: key, defaults: defaults) else { return nil }
        guard !isComplete(dayKey: key, defaults: defaults) else { return nil }
        guard !isSkipped(dayKey: key, defaults: defaults) else { return nil }

        let delay = max(30, min(60, snoozeMinutes))
        guard let candidate = calendar.date(byAdding: .minute, value: delay, to: now)
        else { return nil }

        // Same local night only — do not spill into tomorrow’s morning ritual.
        let tonight = dayKey(for: now, calendar: calendar)
        if dayKey(for: candidate, calendar: calendar) != tonight {
            return nil
        }

        if !PushCadenceSettings.inQuietHours(date: candidate, calendar: calendar) {
            return candidate
        }

        // Park just before quiet start on the same night when possible.
        let quietStart = PushCadenceSettings.quietHoursStartHour
        var comps = calendar.dateComponents([.year, .month, .day], from: now)
        comps.hour = (quietStart + 23) % 24
        comps.minute = 0
        comps.second = 0
        guard let edge = calendar.date(from: comps), edge > now else { return nil }
        if dayKey(for: edge, calendar: calendar) != tonight { return nil }
        if PushCadenceSettings.inQuietHours(date: edge, calendar: calendar) { return nil }
        return edge
    }

    /// True when copy contains banned guilt / sleep-anxiety fragments.
    static func containsBannedLanguage(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return bannedUIFragments.contains { fragment in
            text.contains(fragment) || lowered.contains(fragment.lowercased())
        }
    }
}
