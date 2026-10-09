import Foundation

/// App Group–shared daily glance payload for WidgetKit (NS-62).
///
/// Written by the host app after the daily batch / Daily open; read by the
/// `NorthStarWidget` extension. Keep this type Foundation-only so both targets
/// can compile it without SwiftUI / WidgetKit coupling.
struct WidgetDailyPayload: Codable, Equatable, Sendable {
    /// Local calendar day key `YYYY-MM-DD` the payload was published for.
    var calendarDay: String
    /// 「日主 · 命宮主星」 identity line (may be empty when charts not ready).
    var identity: String
    /// Today's AI one-liner or 宜忌 headline (calm; never alarming "bad luck" chrome).
    var oneLiner: String
    /// Optional 宜 headline crumb (used when `oneLiner` empty).
    var yiJiHeadline: String?
    /// Score categories available before free/premium filtering.
    var scoreCategories: [WidgetScoreCategory]
    /// Whether the publishing user held premium at publish time.
    var isPremium: Bool
    /// ISO-8601 timestamp when the host last published this payload.
    var publishedAt: String

    /// Resolve the glance line: prefer AI one-liner, else 宜忌 headline, else calm placeholder.
    var displayOneLiner: String {
        let primary = oneLiner.trimmingCharacters(in: .whitespacesAndNewlines)
        if !primary.isEmpty { return primary }
        if let yi = yiJiHeadline?.trimmingCharacters(in: .whitespacesAndNewlines), !yi.isEmpty {
            return yi
        }
        return WidgetDailyCopy.placeholderOneLinerZh
    }
}

/// One daily score category chip for the medium widget (NS-62).
struct WidgetScoreCategory: Codable, Equatable, Identifiable, Sendable {
    var id: String
    var title: String
    var score: Int
}

/// Bilingual calm copy for widget faces (繁中 primary).
enum WidgetDailyCopy {
    static let brandZh = "北辰"
    static let placeholderOneLinerZh = "打開查看今日指引"
    static let placeholderOneLinerEn = "Open for today's guidance"
    static let staleTitleZh = "資料稍歇"
    static let staleTitleEn = "Taking a quiet pause"
    static let staleBodyZh = "輕觸更新今日指引"
    static let staleBodyEn = "Tap to refresh today's guidance"
    static let emptyIdentityZh = "北辰"
}

/// Widget kind string shared by host publisher + WidgetKit extension (NS-62).
enum DailyGuidanceWidgetKind {
    static let id = "DailyGuidanceWidget"
}
