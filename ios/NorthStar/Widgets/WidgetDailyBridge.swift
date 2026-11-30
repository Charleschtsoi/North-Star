import Foundation

/// Day-bound face contract for the Home / Lock Screen widget (NS-110 / NS-125).
///
/// Extends the NS-62 App Group payload with a today-date gate: non-today cache
/// never drives the “today” guidance line. NS-125 glance modes switch copy /
/// hierarchy without forking the day-bound or deep-link contract.
enum WidgetDailyBridge {

    /// Resolved glance face for a given wall-clock moment.
    enum FaceKind: String, Equatable, Sendable {
        /// Today's payload with a calm teaser (unread or 「今日一句」 mode).
        case fresh
        /// Today's payload after 「今日已讀」 — calm complete variant.
        case readComplete
        /// Intentional Pause (NS-70) — identity / paused line only.
        case paused
        /// No fresh today payload yet — waiting, never yesterday's guidance.
        case waiting
        /// NS-125 — identity-only calm face (日主·命宮 + optional date).
        case identityOnly
    }

    /// Presentation model after applying the day-bound gate + glance mode.
    struct Face: Equatable, Sendable {
        var kind: FaceKind
        /// Local calendar day the face is claiming (`YYYY-MM-DD`).
        var calendarDay: String
        /// Identity chip (may be empty → brand).
        var identity: String
        /// One-liner shown on the tile (teaser-not-full; never prior-day guidance).
        var oneLiner: String
        /// Active glance mode used for this face (NS-125).
        var glanceMode: WidgetGlanceMode
        /// Underlying today payload when fresh / read / paused / identity;
        /// `nil` when waiting with no usable today cache.
        var payload: WidgetDailyPayload?
    }

    /// Resolve the widget face for `date`, ignoring non-today guidance lines.
    ///
    /// Priority: waiting (stale) → Pause (NS-70) → glance mode (NS-125).
    static func resolveFace(
        payload: WidgetDailyPayload?,
        on date: Date = .now,
        calendar: Calendar = .current,
        glanceMode: WidgetGlanceMode? = nil
    ) -> Face {
        let today = WidgetDailyStore.calendarDay(for: date, calendar: calendar)
        let mode = glanceMode
            ?? payload?.glanceMode
            ?? WidgetGlanceModeSettings.load()

        guard let payload else {
            return Face(
                kind: .waiting,
                calendarDay: today,
                identity: WidgetDailyCopy.emptyIdentityZh,
                oneLiner: WidgetDailyCopy.waitingBodyZh,
                glanceMode: mode,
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
                glanceMode: mode,
                payload: nil
            )
        }

        // NS-70 — Pause face still wins over user glance mode while paused.
        if payload.isPaused {
            return Face(
                kind: .paused,
                calendarDay: today,
                identity: payload.identity,
                oneLiner: payload.displayOneLiner,
                glanceMode: mode,
                payload: payload
            )
        }

        return faceForMode(mode, payload: payload, today: today)
    }

    /// Apply NS-125 glance mode once day-bound + Pause gates have passed.
    private static func faceForMode(
        _ mode: WidgetGlanceMode,
        payload: WidgetDailyPayload,
        today: String
    ) -> Face {
        switch mode {
        case .todayLine:
            // Default teaser sentence — keep showing 今日一句 even after 已讀.
            return Face(
                kind: .fresh,
                calendarDay: today,
                identity: payload.identity,
                oneLiner: payload.displayOneLiner,
                glanceMode: mode,
                payload: payload
            )
        case .identity:
            let dateLine = today.replacingOccurrences(of: "-", with: ".")
            return Face(
                kind: .identityOnly,
                calendarDay: today,
                identity: payload.identity,
                oneLiner: dateLine,
                glanceMode: mode,
                payload: payload
            )
        case .readPrefer:
            if payload.isRead {
                return Face(
                    kind: .readComplete,
                    calendarDay: today,
                    identity: payload.identity,
                    oneLiner: WidgetDailyCopy.readCompleteOneLinerZh,
                    glanceMode: mode,
                    payload: payload
                )
            }
            return Face(
                kind: .fresh,
                calendarDay: today,
                identity: payload.identity,
                oneLiner: payload.displayOneLiner,
                glanceMode: mode,
                payload: payload
            )
        }
    }

    /// Analytics event name when today's teaser is on the face.
    static let freshnessOkEvent = "widget_freshness_ok"
    /// Analytics event name when the waiting / stale-today face is shown.
    static let staleWaitingEvent = "widget_stale_waiting"
    /// Analytics event name when a widget open fails to land on Daily.
    static let deeplinkMissEvent = "widget_deeplink_miss"
    /// Analytics — user changed glance mode in Profile (NS-125).
    static let glanceModeSetEvent = "widget_glance_mode_set"
    /// Analytics — widget face rendered with mode dimension (NS-125).
    static let faceRenderedEvent = "widget_face_rendered"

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
