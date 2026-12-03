import Foundation

/// NS-128 — shared IANA local-time helper for push send-path + ritual day-key.
///
/// **Day-key contract (ADR):** `ritualLocalDate` is `YYYY-MM-DD` in the user's
/// current IANA zone. Morning push idempotency, NS-100 already-done, NS-113
/// Daily (`LocalCalendarDayStore`), and NS-110 widget all share this civil
/// day key — never a bare `+08:00` offset and never server UTC alone.
///
/// Quiet hours (NS-61) and the ritual clock (NS-87) evaluate in
/// `timezoneIANA` at **send / schedule time**. After a TZ jump that would
/// land a fire inside quiet hours, **defer** to the next allowed local
/// window — never fire-through, never silent-drop without reschedule.
enum UserLocalTime {
    private enum Keys {
        static let timezoneIANA = "northstar.push.timezoneIana"
        static let lowConfidence = "northstar.push.timezoneLowConfidence"
        static let lastDeferredDay = "northstar.push.lastDeferredQuietDay"
    }

    static let defaultIANA = "Asia/Taipei"

    /// Analytics event names (NS-50 companions; outside `coreFunnel`).
    static let analyticsTZUpdated = "push_tz_updated"
    static let analyticsDeferredQuiet = "push_deferred_quiet_hours"
    static let analyticsRitualDayKey = "push_ritual_day_key"

    /// Banned guilt / FOMO fragments for TZ travel copy (ethical charter).
    static let bannedUIFragments: [String] = [
        "你睡過了",
        "錯過了今日",
        "you slept through",
        "missed today's fate",
        "補推",
        "補簽",
        "streak",
        "catch up blast",
    ]

    // MARK: - Persistence

    /// Stored IANA id (e.g. `Asia/Taipei`). Nil until first reliable sync.
    static func storedIANA(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: Keys.timezoneIANA)
    }

    /// True when last sync was low-confidence (offset-only / unknown) —
    /// overwrite on next reliable device read; do not send meanwhile.
    static func isLowConfidence(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: Keys.lowConfidence)
    }

    // MARK: - Resolve

    /// Whether `raw` looks like a bare UTC offset (`+08:00`) rather than IANA.
    static func isOffsetOnly(_ raw: String?) -> Bool {
        guard let raw else { return false }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return false }
        if trimmed.contains("/") { return false }
        // Match +08, +08:00, UTC+8, UTC+08:00
        let pattern = #"^(?:UTC)?[+-]\d{1,2}(?::?\d{2})?$"#
        return trimmed.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Resolve a candidate timezone string to a loadable IANA id + confidence.
    static func resolve(
        _ raw: String?,
        fallback: String = defaultIANA
    ) -> (iana: String, confidence: Confidence) {
        let trimmed = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return (fallback, .low)
        }
        if isOffsetOnly(trimmed) {
            return (fallback, .low)
        }
        guard TimeZone(identifier: trimmed) != nil else {
            return (fallback, .low)
        }
        return (trimmed, .high)
    }

    enum Confidence: String, Equatable, Sendable {
        case high
        case low
    }

    // MARK: - Ritual day key

    /// Shared `YYYY-MM-DD` ritual local date in `timeZone`.
    static func ritualLocalDate(
        for date: Date = .now,
        timeZone: TimeZone = .current
    ) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = timeZone
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 1970
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    /// Calendar bound to a stored / device IANA zone for quiet-hours eval.
    static func calendar(iana: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = TimeZone(identifier: iana) ?? .current
        return calendar
    }

    /// Quiet-hours check evaluated in the given IANA zone (send-time).
    static func isInQuietHours(
        date: Date = .now,
        iana: String? = nil,
        startHour: Int? = nil,
        endHour: Int? = nil,
        defaults: UserDefaults = .standard
    ) -> Bool {
        let zoneId = iana
            ?? storedIANA(defaults: defaults)
            ?? TimeZone.current.identifier
        let resolved = resolve(zoneId)
        let cal = calendar(iana: resolved.iana)
        return PushCadenceSettings.inQuietHours(
            date: date,
            calendar: cal,
            startHour: startHour,
            endHour: endHour
        )
    }

    /// Next local instant at quiet-hours end (defer target).
    static func nextQuietHoursOpen(
        after date: Date = .now,
        iana: String? = nil,
        startHour: Int? = nil,
        endHour: Int? = nil,
        defaults: UserDefaults = .standard
    ) -> Date {
        let zoneId = iana
            ?? storedIANA(defaults: defaults)
            ?? TimeZone.current.identifier
        let resolved = resolve(zoneId)
        let cal = calendar(iana: resolved.iana)
        let end = endHour ?? PushCadenceSettings.quietHoursEndHour
        var comps = cal.dateComponents([.year, .month, .day], from: date)
        comps.hour = end
        comps.minute = 0
        comps.second = 0
        var candidate = cal.date(from: comps) ?? date
        if candidate <= date {
            candidate = cal.date(byAdding: .day, value: 1, to: candidate) ?? candidate.addingTimeInterval(86400)
        }
        var guardCount = 0
        while isInQuietHours(
            date: candidate,
            iana: resolved.iana,
            startHour: startHour,
            endHour: endHour,
            defaults: defaults
        ), guardCount < 48 {
            candidate = cal.date(byAdding: .hour, value: 1, to: candidate)
                ?? candidate.addingTimeInterval(3600)
            guardCount += 1
        }
        return candidate
    }

    // MARK: - Device sync / travel

    struct SyncResult: Equatable, Sendable {
        let changed: Bool
        let previousIANA: String?
        let currentIANA: String
        let confidence: Confidence
        let lowConfidenceDefer: Bool
    }

    /// Persist device `TimeZone.current.identifier` when it meaningfully changes.
    ///
    /// - Returns: Whether stored IANA changed (callers cancel + reschedule once).
    @discardableResult
    static func syncFromDevice(
        deviceIANA: String = TimeZone.current.identifier,
        defaults: UserDefaults = .standard,
        trackAnalytics: Bool = true
    ) -> SyncResult {
        let resolved = resolve(deviceIANA)
        let previous = storedIANA(defaults: defaults)
        let wasLow = isLowConfidence(defaults: defaults)

        if resolved.confidence == .low {
            // Conservative: keep prior high-confidence IANA if any; mark low.
            defaults.set(true, forKey: Keys.lowConfidence)
            if previous == nil {
                defaults.set(resolved.iana, forKey: Keys.timezoneIANA)
            }
            return SyncResult(
                changed: false,
                previousIANA: previous,
                currentIANA: previous ?? resolved.iana,
                confidence: .low,
                lowConfidenceDefer: true
            )
        }

        let changed: Bool
        if let previous, !wasLow {
            changed = previous != resolved.iana
        } else {
            // First reliable read, or overwriting a low-confidence stub.
            changed = previous != resolved.iana || wasLow
        }

        defaults.set(resolved.iana, forKey: Keys.timezoneIANA)
        defaults.set(false, forKey: Keys.lowConfidence)

        if changed, trackAnalytics {
            AnalyticsService.shared.trackPushTZUpdated(
                from: previous,
                to: resolved.iana
            )
        }

        return SyncResult(
            changed: changed,
            previousIANA: previous,
            currentIANA: resolved.iana,
            confidence: .high,
            lowConfidenceDefer: false
        )
    }

    /// Whether a fire date should be deferred (quiet hours or low-confidence TZ).
    static func shouldDeferFire(
        date: Date,
        defaults: UserDefaults = .standard
    ) -> (defer: Bool, reason: String?) {
        if isLowConfidence(defaults: defaults) {
            return (true, "low_confidence_tz")
        }
        if isInQuietHours(date: date, defaults: defaults) {
            return (true, "quiet_hours")
        }
        return (false, nil)
    }

    /// Record that a morning was deferred for `dayKey` (idempotent analytics).
    static func noteDeferredQuietHours(
        dayKey: String,
        reason: String,
        defaults: UserDefaults = .standard,
        trackAnalytics: Bool = true
    ) {
        let last = defaults.string(forKey: Keys.lastDeferredDay)
        defaults.set(dayKey, forKey: Keys.lastDeferredDay)
        guard trackAnalytics, last != dayKey else { return }
        AnalyticsService.shared.trackPushDeferredQuietHours(
            dayKey: dayKey,
            reason: reason
        )
    }

    /// Emit ritual day-key analytics once per schedule path.
    static func trackRitualDayKey(
        dayKey: String,
        iana: String? = nil,
        defaults: UserDefaults = .standard
    ) {
        let zone = iana
            ?? storedIANA(defaults: defaults)
            ?? TimeZone.current.identifier
        AnalyticsService.shared.trackPushRitualDayKey(
            dayKey: dayKey,
            timezoneIANA: zone
        )
    }
}
