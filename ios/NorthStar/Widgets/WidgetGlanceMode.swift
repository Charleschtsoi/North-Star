import Foundation

/// Home / Lock Screen widget glance-mode preference (NS-125).
///
/// Three faces the user can pick in Profile — so the tile stays personally useful
/// without paywalled spoilers, streak chrome, or casino meters.
///
/// Shared by host app + WidgetKit extension (Foundation-only).
enum WidgetGlanceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    /// 「今日一句」 — default teaser sentence (even after 「今日已讀」).
    case todayLine = "today_line"
    /// 「日主·命宮」 — identity-only calm; no guidance paragraph / scores / 宜忌.
    case identity = "identity"
    /// 「已收到」優先 — when `isRead`, calm finished face; else 今日一句 teaser.
    case readPrefer = "read_prefer"

    var id: String { rawValue }

    /// Default glance mode when unset — 「今日一句」.
    static let `default`: WidgetGlanceMode = .todayLine

    /// App Group key for the persisted preference (alongside payload).
    static let storageKey = "northstar.widget.glanceMode"

    /// 繁中 primary label for Settings / Profile picker.
    var labelZh: String {
        switch self {
        case .todayLine: return "今日一句"
        case .identity: return "日主·命宮"
        case .readPrefer: return "已收到優先"
        }
    }

    /// English secondary label for Settings / Profile picker.
    var labelEn: String {
        switch self {
        case .todayLine: return "Today's line"
        case .identity: return "Day Master · Life Palace"
        case .readPrefer: return "Received first"
        }
    }

    /// Caption under the mode name (繁中).
    var detailZh: String {
        switch self {
        case .todayLine: return "小工具以今日一句為主"
        case .identity: return "只放日主·命宮，安靜一點"
        case .readPrefer: return "今日已讀後顯示「已收到」"
        }
    }

    /// Caption under the mode name (EN).
    var detailEn: String {
        switch self {
        case .todayLine: return "Lead with today's one-liner"
        case .identity: return "Identity only — quieter tile"
        case .readPrefer: return "Show calm 「已收到」 after Daily complete"
        }
    }

    /// Picker row title with 繁中 primary / EN secondary.
    func pickerLabel(languageIsEnglish: Bool) -> String {
        languageIsEnglish ? "\(labelEn) · \(labelZh)" : "\(labelZh) · \(labelEn)"
    }

    /// Decode from raw / payload string; unknown → default.
    static func resolve(_ raw: String?) -> WidgetGlanceMode {
        guard let raw, let mode = WidgetGlanceMode(rawValue: raw) else {
            return .default
        }
        return mode
    }
}

/// App Group preference reader/writer for widget glance mode (NS-125).
///
/// Host app calls `WidgetDailyPublisher.setGlanceMode` to persist + reload.
enum WidgetGlanceModeSettings {
    /// Load preference from App Group (falls back to standard defaults in tests).
    static func load(defaults: UserDefaults? = UserDefaults(suiteName: WidgetDailyStore.appGroupID)) -> WidgetGlanceMode {
        let suite = defaults ?? .standard
        return WidgetGlanceMode.resolve(suite.string(forKey: WidgetGlanceMode.storageKey))
    }

    /// Persist preference and return the stored mode.
    @discardableResult
    static func save(
        _ mode: WidgetGlanceMode,
        defaults: UserDefaults? = UserDefaults(suiteName: WidgetDailyStore.appGroupID)
    ) -> WidgetGlanceMode {
        let suite = defaults ?? .standard
        suite.set(mode.rawValue, forKey: WidgetGlanceMode.storageKey)
        return mode
    }
}
