import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Host-app publisher that writes the App Group payload and reloads timelines (NS-62).
enum WidgetDailyPublisher {
    /// Analytics event name for widget taps (NS-50 companion).
    static let analyticsEventName = "widget_tap"

    /// Build + persist a payload from Daily guidance + identity + entitlement.
    @discardableResult
    static func publish(
        guidance: DailyGuidance,
        identity: String?,
        isPremium: Bool,
        date: Date = .now,
        store: WidgetDailyStore = WidgetDailyStore(),
        calendar: Calendar = .current
    ) -> WidgetDailyPayload {
        let day = WidgetDailyStore.calendarDay(for: date, calendar: calendar)
        let yiHeadline: String? = {
            if let first = guidance.doList.first, !first.isEmpty {
                return "宜 · \(first)"
            }
            return nil
        }()
        let categories = guidance.categories.map {
            WidgetScoreCategory(id: $0.id, title: $0.title, score: $0.score)
        }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let payload = WidgetDailyPayload(
            calendarDay: day,
            identity: (identity?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap {
                $0.isEmpty ? nil : $0
            } ?? WidgetDailyCopy.emptyIdentityZh,
            oneLiner: guidance.headline,
            yiJiHeadline: yiHeadline,
            scoreCategories: categories,
            isPremium: isPremium,
            publishedAt: formatter.string(from: date)
        )
        _ = store.save(payload)
        reloadTimelines()
        return payload
    }

    /// Ask WidgetKit to reload (no-op when WidgetKit unavailable, e.g. unit-test host).
    static func reloadTimelines() {
#if canImport(WidgetKit)
        WidgetCenter.shared.reloadTimelines(ofKind: DailyGuidanceWidgetKind.id)
#endif
    }
}
