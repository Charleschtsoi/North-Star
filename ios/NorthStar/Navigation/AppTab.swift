import Foundation

/// Product Spec §3.2 five-tab IA — order is source of truth for the shell.
///
/// Tabs (左→右): 命盤 / 每日 / 合盤 / 探索 / 我的
enum AppTab: Int, CaseIterable, Identifiable, Sendable {
    case charts = 0
    case daily = 1
    case match = 2
    case explore = 3
    case profile = 4

    var id: Int { rawValue }

    /// UserDefaults / AppStorage key for selected-tab restore on relaunch.
    static let persistenceKey = "northstar.selectedTab"

    /// URL schemes registered in Info.plist for deep links.
    static let urlSchemes: Set<String> = ["northstar", "beichen"]

    /// Traditional Chinese tab labels (繁體中文).
    var titleZh: String {
        switch self {
        case .charts: return "命盤"
        case .daily: return "每日"
        case .match: return "合盤"
        case .explore: return "探索"
        case .profile: return "我的"
        }
    }

    /// SF Symbol for the tab item (line-art 水墨-adjacent).
    var systemImage: String {
        switch self {
        case .charts: return "square.grid.3x3"
        case .daily: return "sun.min"
        case .match: return "person.2"
        case .explore: return "sparkles"
        case .profile: return "person"
        }
    }

    /// English path segment used in `northstar://tab/{slug}`.
    var deepLinkSlug: String {
        switch self {
        case .charts: return "charts"
        case .daily: return "daily"
        case .match: return "match"
        case .explore: return "explore"
        case .profile: return "profile"
        }
    }

    /// Canonical deep-link URL for this tab.
    var deepLinkURL: URL {
        URL(string: "northstar://tab/\(deepLinkSlug)")!
    }

    /// Spec §3.2 ordered titles — used by shell tests and IA checks.
    static var orderedTitlesZh: [String] {
        allCases.map(\.titleZh)
    }

    /// Restore a persisted raw value; invalid / missing → 命盤 (first Spec tab).
    static func restored(rawValue: Int?) -> AppTab {
        guard let rawValue, let tab = AppTab(rawValue: rawValue) else {
            return .charts
        }
        return tab
    }

    /// Parse deep links such as:
    /// - `northstar://tab/charts`
    /// - `northstar://tab/命盤`
    /// - `northstar://daily` (host-as-slug shorthand)
    /// - `beichen://tab/profile`
    static func from(url: URL) -> AppTab? {
        guard let scheme = url.scheme?.lowercased(), urlSchemes.contains(scheme) else {
            return nil
        }

        let host = (url.host ?? "").lowercased()
        let pathParts = url.path
            .split(separator: "/")
            .map { String($0) }

        // northstar://tab/{slug}
        if host == "tab", let slug = pathParts.first {
            return from(slug: slug)
        }

        // northstar://{slug}  or  northstar:///{slug}
        if !host.isEmpty, host != "tab" {
            return from(slug: host)
        }
        if host.isEmpty, let slug = pathParts.first {
            return from(slug: slug)
        }

        return nil
    }

    /// Map English slug or 繁中 title to a tab.
    static func from(slug: String) -> AppTab? {
        let key = slug.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return nil }
        let lower = key.lowercased()

        for tab in allCases {
            if tab.deepLinkSlug == lower { return tab }
            if tab.titleZh == key { return tab }
        }
        return nil
    }
}

/// Dual chart systems available from 命盤 at launch (NS-25 / NS-27 / Spec §3.3).
enum ChartLaunchSystems {
    /// Segment titles shown on the Charts tab at MVP launch — mirrors `ChartSystem`.
    static var titlesZh: [String] { ChartSystem.segmentedTitlesZh }

    static var isDualAvailableAtLaunch: Bool {
        titlesZh.count == 2
            && titlesZh.contains("八字")
            && titlesZh.contains("紫微")
    }
}
