import Foundation

/// App Group persistence for the glanceable daily widget payload (NS-62).
///
/// Suite: `group.app.beichen.ios`. Key: `northstar.widget.dailyPayload`.
struct WidgetDailyStore: Sendable {
    static let appGroupID = "group.app.beichen.ios"
    static let payloadKey = "northstar.widget.dailyPayload"

    private let defaults: UserDefaults?

    /// Production store backed by the shared App Group suite.
    init(appGroupID: String = WidgetDailyStore.appGroupID) {
        self.defaults = UserDefaults(suiteName: appGroupID)
    }

    /// Test / preview store with an injected suite.
    init(defaults: UserDefaults?) {
        self.defaults = defaults
    }

    /// Persist a payload for the widget TimelineProvider.
    @discardableResult
    func save(_ payload: WidgetDailyPayload) -> Bool {
        guard let defaults else { return false }
        do {
            let data = try JSONEncoder().encode(payload)
            defaults.set(data, forKey: Self.payloadKey)
            return true
        } catch {
            return false
        }
    }

    /// Load the last published payload, if any.
    func load() -> WidgetDailyPayload? {
        guard let defaults, let data = defaults.data(forKey: Self.payloadKey) else {
            return nil
        }
        return try? JSONDecoder().decode(WidgetDailyPayload.self, from: data)
    }

    /// Remove cached payload (tests / logout).
    func clear() {
        defaults?.removeObject(forKey: Self.payloadKey)
    }

    /// Format a local calendar day key `YYYY-MM-DD`.
    static func calendarDay(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let y = parts.year ?? 0
        let m = parts.month ?? 0
        let d = parts.day ?? 0
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    /// True when `payload.calendarDay` matches today's local day key.
    static func isFresh(
        _ payload: WidgetDailyPayload,
        on date: Date = .now,
        calendar: Calendar = .current
    ) -> Bool {
        payload.calendarDay == calendarDay(for: date, calendar: calendar)
    }
}
