import Foundation

/// Deep-link contract for widget taps → Daily fortune (NS-62 / NS-110).
///
/// Canonical form: `northstar://tab/daily?from=widget&day=YYYY-MM-DD`.
/// Cold `onOpenURL` and warm URL handlers must land on Daily for that day —
/// never bare root / Home as the success path when Daily exists.
enum WidgetDeepLink {
    /// Query value identifying widget as the open source.
    static let sourceQueryValue = "widget"
    /// Query key for the local calendar day the widget face claimed.
    static let dayQueryKey = "day"

    /// Canonical widget URL for today (or an explicit `calendarDay`).
    static func dailyURL(calendarDay: String? = nil, date: Date = .now, calendar: Calendar = .current) -> URL {
        var components = URLComponents(url: AppTab.daily.deepLinkURL, resolvingAgainstBaseURL: false)!
        var items: [URLQueryItem] = [URLQueryItem(name: "from", value: sourceQueryValue)]
        let day = calendarDay ?? WidgetDailyStore.calendarDay(for: date, calendar: calendar)
        items.append(URLQueryItem(name: dayQueryKey, value: day))
        components.queryItems = items
        return components.url!
    }

    /// Convenience: today's widget URL (keeps NS-62 call sites compiling).
    static var dailyURL: URL {
        dailyURL(calendarDay: nil)
    }

    /// True when the URL was produced by a widget tap (or equivalent `from=widget`).
    static func isWidgetSource(_ url: URL) -> Bool {
        guard AppTab.from(url: url) == .daily else { return false }
        guard let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else {
            return false
        }
        return items.contains { $0.name == "from" && $0.value == sourceQueryValue }
    }

    /// Parse `day=YYYY-MM-DD` from a widget (or Daily) deep-link.
    static func calendarDay(from url: URL) -> String? {
        guard let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else {
            return nil
        }
        let raw = items.first(where: { $0.name == dayQueryKey })?.value?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let raw, !raw.isEmpty else { return nil }
        return raw
    }
}
