import Foundation

/// Deep-link contract for widget taps → Daily fortune (NS-62 / NS-32).
enum WidgetDeepLink {
    /// Query value identifying widget as the open source.
    static let sourceQueryValue = "widget"

    /// Canonical widget URL: `northstar://tab/daily?from=widget`.
    static var dailyURL: URL {
        var components = URLComponents(url: AppTab.daily.deepLinkURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "from", value: sourceQueryValue)]
        return components.url!
    }

    /// True when the URL was produced by a widget tap (or equivalent `from=widget`).
    static func isWidgetSource(_ url: URL) -> Bool {
        guard AppTab.from(url: url) == .daily else { return false }
        guard let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else {
            return false
        }
        return items.contains { $0.name == "from" && $0.value == sourceQueryValue }
    }
}
