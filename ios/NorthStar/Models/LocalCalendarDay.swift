import Foundation
import Combine

/// NS-113 — in-app local calendar day binding for Daily freshness.
///
/// Seeds at launch and bumps when `scenePhase` becomes `.active` on a new day,
/// or when `.NSCalendarDayChanged` / significant-time-change fires while the app
/// is foregrounded. Day keys use the same `YYYY-MM-DD` format as
/// ``WidgetDailyStore/calendarDay(for:calendar:)`` (NS-110) so App Group widgets
/// and in-app Daily never drift.
///
/// Freshness serves trust — never FOMO “you missed yesterday” chrome.
@MainActor
final class LocalCalendarDayStore: ObservableObject {
    /// Currently bound local calendar day (`YYYY-MM-DD`).
    @Published private(set) var boundDay: String

    /// True after a rollover until today’s lead is confirmed ready (calm skeleton).
    @Published private(set) var isAwaitingTodayPayload: Bool

    /// Last rollover trigger (tests / debug).
    private(set) var lastRolloverTrigger: RolloverTrigger?

    /// Analytics event name (NS-50 companion; outside `coreFunnel`).
    static let analyticsEventName = "daily_day_rollover"

    /// Forbidden UI tokens — no missed-day guilt on rollover (AC + ethical charter).
    static let bannedUIFragments: [String] = [
        "錯過昨天",
        "你錯過了",
        "you missed",
        "missed yesterday",
        "補簽",
        "斷簽",
        "streak",
        "broken-flame",
        "Live Activity",
        "Live Activities",
    ]

    /// Rollover analytics `trigger` property values.
    enum RolloverTrigger: String, Equatable, Sendable {
        case foreground
        case calendarDayChanged = "calendar_day_changed"
        case coldOpen = "cold_open"
    }

    private static let boundDayDefaultsKey = "northstar.daily.boundDay"

    private let calendar: Calendar
    private let defaults: UserDefaults

    /// - Parameters:
    ///   - now: Wall clock used to seed / compare the bound day.
    ///   - calendar: Local calendar (tests inject a fixed calendar).
    ///   - defaults: Persistence for the last bound day key.
    ///   - trackColdOpenIfNeeded: When stored day ≠ today at init, emit `cold_open`.
    init(
        now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard,
        trackColdOpenIfNeeded: Bool = false
    ) {
        self.calendar = calendar
        self.defaults = defaults
        let today = Self.dayKey(for: now, calendar: calendar)
        let stored = defaults.string(forKey: Self.boundDayDefaultsKey)
        if let stored, stored == today {
            self.boundDay = stored
            self.isAwaitingTodayPayload = false
        } else {
            self.boundDay = today
            defaults.set(today, forKey: Self.boundDayDefaultsKey)
            self.isAwaitingTodayPayload = stored != nil && stored != today
            if trackColdOpenIfNeeded, stored != nil, stored != today {
                self.lastRolloverTrigger = .coldOpen
                AnalyticsService.shared.trackDailyDayRollover(
                    trigger: RolloverTrigger.coldOpen.rawValue,
                    dayKey: today
                )
            }
        }
    }

    /// Local calendar day key aligned with NS-110 App Group `calendarDay`.
    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        WidgetDailyStore.calendarDay(for: date, calendar: calendar)
    }

    /// Resolve which day key Daily should treat as “today” for undated opens.
    ///
    /// Explicit deep-link / notification `day=` still wins for destination routing;
    /// undated opens always mean the bound local today.
    static func resolveDisplayDayKey(
        explicitDeepLinkDay: String?,
        boundDay: String
    ) -> String {
        let trimmed = explicitDeepLinkDay?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmed, !trimmed.isEmpty {
            return trimmed
        }
        return boundDay
    }

    /// Parse `YYYY-MM-DD` to a noon-local `Date` for guidance lookup.
    static func date(fromDayKey key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var comps = DateComponents()
        comps.year = parts[0]
        comps.month = parts[1]
        comps.day = parts[2]
        comps.hour = 12
        return calendar.date(from: comps)
    }

    /// Ensure `boundDay` matches the local calendar day of `now`.
    ///
    /// - Returns: `true` when a rollover occurred (new day bound).
    @discardableResult
    func ensureBound(
        now: Date = .now,
        trigger: RolloverTrigger,
        trackAnalytics: Bool = true
    ) -> Bool {
        let today = Self.dayKey(for: now, calendar: calendar)
        if boundDay == today {
            return false
        }
        boundDay = today
        defaults.set(today, forKey: Self.boundDayDefaultsKey)
        lastRolloverTrigger = trigger
        isAwaitingTodayPayload = true
        if trackAnalytics {
            AnalyticsService.shared.trackDailyDayRollover(
                trigger: trigger.rawValue,
                dayKey: today
            )
        }
        return true
    }

    /// Clear the post-rollover skeleton gate once today’s lead is ready.
    func markTodayPayloadReady() {
        isAwaitingTodayPayload = false
    }

    /// Whether `candidate` lead is stale relative to the bound day chrome.
    ///
    /// Used to refuse painting yesterday’s 「今日一句」 under today’s date key.
    static func isStaleLead(
        boundDay: String,
        leadDayKey: String?
    ) -> Bool {
        guard let leadDayKey, !leadDayKey.isEmpty else { return false }
        return leadDayKey != boundDay
    }
}
