import Foundation

/// Day-bound face contract for the Home / Lock Screen widget (NS-110).
///
/// Extends the NS-62 App Group payload with a today-date gate: non-today cache
/// never drives the “today” guidance line. Timeline / deep-link helpers live
/// here so the host app and WidgetKit extension share one policy.
enum WidgetDailyBridge {

    /// Resolved glance face for a given wall-clock moment.
    enum FaceKind: String, Equatable, Sendable {
        /// Today's payload with a calm teaser (unread).
        case fresh
        /// Today's payload after 「今日已讀」 — calm complete variant.
        case readComplete
        /// Intentional Pause (NS-70) — identity / paused line only.
        case paused
        /// No fresh today payload yet — waiting, never yesterday's guidance.
        case waiting
    }

    /// Presentation model after applying the day-bound gate.
    struct Face: Equatable, Sendable {
        var kind: FaceKind
        /// Local calendar day the face is claiming (`YYYY-MM-DD`).
        var calendarDay: String
        /// Identity chip (may be empty → brand).
        var identity: String
        /// One-liner shown on the tile (teaser-not-full; never prior-day guidance).
        var oneLiner: String
        /// Underlying today payload when fresh / read / paused; `nil` when waiting
        /// with no usable today cache (identity may still come from last publish).
        var payload: WidgetDailyPayload?
    }

    /// Resolve the widget face for `date`, ignoring non-today guidance lines.
    static func resolveFace(
        payload: WidgetDailyPayload?,
        on date: Date = .now,
        calendar: Calendar = .current
    ) -> Face {
        let today = WidgetDailyStore.calendarDay(for: date, calendar: calendar)
        guard let payload else {
            return Face(
                kind: .waiting,
                calendarDay: today,
                identity: WidgetDailyCopy.emptyIdentityZh,
                oneLiner: WidgetDailyCopy.waitingBodyZh,
                payload: nil
            )
        }

        let fresh = WidgetDailyStore.isFresh(payload, on: date, calendar: calendar)
        if !fresh {
            // Keep last identity only — never yesterday's guidance as “today.”
            let identity = payload.identity.trimmingCharacters(in: .whitespacesAndNewlines)
            return Face(
                kind: .waiting,
                calendarDay: today,
                identity: identity.isEmpty ? WidgetDailyCopy.emptyIdentityZh : identity,
                oneLiner: WidgetDailyCopy.waitingBodyZh,
                payload: nil
            )
        }

        if payload.isPaused {
            return Face(
                kind: .paused,
                calendarDay: today,
                identity: payload.identity,
                oneLiner: payload.displayOneLiner,
                payload: payload
            )
        }

        if payload.isRead {
            return Face(
                kind: .readComplete,
                calendarDay: today,
                identity: payload.identity,
                oneLiner: WidgetDailyCopy.readCompleteOneLinerZh,
                payload: payload
            )
        }

        return Face(
            kind: .fresh,
            calendarDay: today,
            identity: payload.identity,
            oneLiner: payload.displayOneLiner,
            payload: payload
        )
    }

    /// Analytics event name when today's teaser is on the face.
    static let freshnessOkEvent = "widget_freshness_ok"
    /// Analytics event name when the waiting / stale-today face is shown.
    static let staleWaitingEvent = "widget_stale_waiting"
    /// Analytics event name when a widget open fails to land on Daily.
    static let deeplinkMissEvent = "widget_deeplink_miss"

    /// Next local midnight (or shortly after) so WidgetKit can roll without an app open.
    static func nextMidnight(
        after date: Date = .now,
        calendar: Calendar = .current
    ) -> Date {
        calendar.nextDate(
            after: date,
            matching: DateComponents(hour: 0, minute: 0, second: 0),
            matchingPolicy: .nextTime
        ) ?? date.addingTimeInterval(60 * 60 * 24)
    }

    /// Post-midnight reload nudge (~00:05) so the waiting face appears promptly.
    static func nextPostMidnightReload(
        after date: Date = .now,
        calendar: Calendar = .current
    ) -> Date {
        calendar.nextDate(
            after: date,
            matching: DateComponents(hour: 0, minute: 5, second: 0),
            matchingPolicy: .nextTime
        ) ?? nextMidnight(after: date, calendar: calendar).addingTimeInterval(5 * 60)
    }

    /// Timeline dates: now + next midnight (day-bound rollover without app open).
    static func timelineDates(
        from date: Date = .now,
        calendar: Calendar = .current
    ) -> [Date] {
        let midnight = nextMidnight(after: date, calendar: calendar)
        return [date, midnight]
    }
}
