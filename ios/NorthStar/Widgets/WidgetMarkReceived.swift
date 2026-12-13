import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// NS-138 — shared 「今日已收」 mark path for WidgetKit App Intent + host.
///
/// Writes the same day-bound ritual-complete flag as NS-78
/// (`northstar.morningRitual.complete.{YYYY-MM-DD}`) into the App Group suite,
/// flips `WidgetDailyPayload.isRead`, and reloads timelines — without opening
/// the host app. Analytics events are queued for the host to flush (extension
/// cannot import `AnalyticsService`).
enum WidgetMarkReceived {

    /// Analytics — first successful widget mark for the ritual day-key.
    static let markReceivedEvent = "widget_mark_received"
    /// Analytics — control tapped when already received today.
    static let alreadyDoneEvent = "widget_mark_received_already_done"

    /// App Group queue for host flush (NS-50 companions; no sentence / PII).
    static let pendingAnalyticsKey = "northstar.widget.pendingMarkReceivedAnalytics"

    /// Same key prefix as ``MorningRitualStore`` complete flag (NS-78 SoT).
    static let ritualCompletePrefix = "northstar.morningRitual.complete."

    /// Copy tokens (繁中 primary) — calm receipt, never streak/shame.
    enum Copy {
        static let ctaZh = "今日已收"
        static let ctaEn = "Mark received"
        static let doneZh = "今日已收"
        static let doneEn = "Received today"
        static let doneOneLinerZh = "已收到 · 明日再候"
    }

    /// Forbidden UI tokens — streak / flame / chain (AC + ethical charter).
    static let bannedUIFragments: [String] = [
        "連續",
        "斷簽",
        "破功",
        "streak",
        "flame",
        "火焰",
        "don't break",
        "don't break the chain",
        "進度條",
    ]

    /// Outcome of a mark attempt (no paywall path).
    enum Outcome: String, Equatable, Sendable {
        /// Newly marked for the ritual day-key.
        case marked
        /// Already complete / isRead for that day.
        case alreadyDone
        /// Pause face — mark is a no-op (still no app open).
        case paused
    }

    /// Ritual day-key `YYYY-MM-DD` (aligns NS-78 / NS-110 / NS-128 local civil day).
    static func ritualDayKey(
        for date: Date = .now,
        calendar: Calendar = .current
    ) -> String {
        WidgetDailyStore.calendarDay(for: date, calendar: calendar)
    }

    /// Whether the shared App Group (or injected suite) already has received today.
    static func isReceived(
        dayKey: String,
        defaults: UserDefaults? = UserDefaults(suiteName: WidgetDailyStore.appGroupID)
    ) -> Bool {
        guard let defaults else { return false }
        return defaults.bool(forKey: ritualCompletePrefix + dayKey)
    }

    /// Fast mark path for the widget App Intent (and tests).
    ///
    /// - Writes NS-78 complete flag into App Group
    /// - Sets today's payload `isRead = true` when cache is fresh
    /// - Reloads WidgetKit timelines
    /// - Queues analytics for host flush
    @discardableResult
    static func perform(
        date: Date = .now,
        store: WidgetDailyStore = WidgetDailyStore(),
        calendar: Calendar = .current,
        defaults: UserDefaults? = UserDefaults(suiteName: WidgetDailyStore.appGroupID),
        trackAnalytics: Bool = true
    ) -> Outcome {
        let dayKey = ritualDayKey(for: date, calendar: calendar)
        let suite = defaults

        if let payload = store.load(), payload.isPaused, WidgetDailyStore.isFresh(payload, on: date, calendar: calendar) {
            if trackAnalytics {
                enqueueAnalytics(event: alreadyDoneEvent, calendarDay: dayKey, defaults: suite)
            }
            reloadTimelines()
            return .paused
        }

        let already =
            isReceived(dayKey: dayKey, defaults: suite)
            || (store.load().map { WidgetDailyStore.isFresh($0, on: date, calendar: calendar) && $0.isRead } ?? false)

        if already {
            // Keep payload + flag aligned even if one side lagged.
            writeRitualComplete(dayKey: dayKey, defaults: suite)
            _ = markPayloadRead(store: store, date: date, calendar: calendar)
            reloadTimelines()
            if trackAnalytics {
                enqueueAnalytics(event: alreadyDoneEvent, calendarDay: dayKey, defaults: suite)
            }
            return .alreadyDone
        }

        writeRitualComplete(dayKey: dayKey, defaults: suite)
        _ = markPayloadRead(store: store, date: date, calendar: calendar)
        reloadTimelines()
        if trackAnalytics {
            enqueueAnalytics(event: markReceivedEvent, calendarDay: dayKey, defaults: suite)
        }
        return .marked
    }

    /// Persist NS-78 day-bound complete into the shared suite.
    static func writeRitualComplete(
        dayKey: String,
        defaults: UserDefaults? = UserDefaults(suiteName: WidgetDailyStore.appGroupID)
    ) {
        defaults?.set(true, forKey: ritualCompletePrefix + dayKey)
    }

    /// Flip `isRead` on today's cached payload (no-op when missing / stale day).
    @discardableResult
    static func markPayloadRead(
        store: WidgetDailyStore = WidgetDailyStore(),
        date: Date = .now,
        calendar: Calendar = .current
    ) -> WidgetDailyPayload? {
        guard var payload = store.load() else {
            return nil
        }
        let today = ritualDayKey(for: date, calendar: calendar)
        guard payload.calendarDay == today else {
            return payload
        }
        payload.isRead = true
        _ = store.save(payload)
        return payload
    }

    /// Ask WidgetKit to reload (no-op when WidgetKit unavailable).
    static func reloadTimelines() {
#if canImport(WidgetKit)
        WidgetCenter.shared.reloadTimelines(ofKind: DailyGuidanceWidgetKind.id)
#endif
    }

    // MARK: - Pending analytics (host flush)

    struct PendingEvent: Codable, Equatable, Sendable {
        var event: String
        var calendarDay: String
        var queuedAt: Double
    }

    static func enqueueAnalytics(
        event: String,
        calendarDay: String,
        defaults: UserDefaults? = UserDefaults(suiteName: WidgetDailyStore.appGroupID)
    ) {
        guard let defaults else { return }
        var pending = loadPending(defaults: defaults)
        pending.append(
            PendingEvent(
                event: event,
                calendarDay: calendarDay,
                queuedAt: Date().timeIntervalSince1970
            )
        )
        // Cap queue — extension may fire repeatedly before host opens.
        if pending.count > 20 {
            pending = Array(pending.suffix(20))
        }
        if let data = try? JSONEncoder().encode(pending) {
            defaults.set(data, forKey: pendingAnalyticsKey)
        }
    }

    static func loadPending(
        defaults: UserDefaults? = UserDefaults(suiteName: WidgetDailyStore.appGroupID)
    ) -> [PendingEvent] {
        guard let defaults, let data = defaults.data(forKey: pendingAnalyticsKey) else {
            return []
        }
        return (try? JSONDecoder().decode([PendingEvent].self, from: data)) ?? []
    }

    /// Drain queued widget mark analytics into the host tracker; clear queue.
    @discardableResult
    static func flushPendingAnalytics(
        defaults: UserDefaults? = UserDefaults(suiteName: WidgetDailyStore.appGroupID),
        track: (String, String) -> Void
    ) -> Int {
        let pending = loadPending(defaults: defaults)
        guard !pending.isEmpty else { return 0 }
        for item in pending {
            track(item.event, item.calendarDay)
        }
        defaults?.removeObject(forKey: pendingAnalyticsKey)
        return pending.count
    }
}
