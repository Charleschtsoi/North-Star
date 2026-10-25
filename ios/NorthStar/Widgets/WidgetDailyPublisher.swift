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
        calendar: Calendar = .current,
        isPaused: Bool = GuidancePauseSettings.isPaused
    ) -> WidgetDailyPayload {
        let day = WidgetDailyStore.calendarDay(for: date, calendar: calendar)
        let yiHeadline: String? = {
            if isPaused { return nil }
            // NS-89 — agency framing 「今日可選」; keep payload key yiJiHeadline.
            return DailyAgencyOptionMapper.widgetHeadline(from: guidance)
        }()
        let categories = guidance.categories.map {
            WidgetScoreCategory(id: $0.id, title: $0.title, score: $0.score)
        }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let resolvedIdentity: String = {
            if isPaused {
                if let kept = GuidancePauseSettings.lastIdentityLine?
                    .trimmingCharacters(in: .whitespacesAndNewlines), !kept.isEmpty {
                    return kept
                }
            }
            return (identity?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap {
                $0.isEmpty ? nil : $0
            } ?? WidgetDailyCopy.emptyIdentityZh
        }()
        if !isPaused, let identity, !identity.isEmpty {
            GuidancePauseSettings.lastIdentityLine = identity
        }
        let payload = WidgetDailyPayload(
            calendarDay: day,
            identity: resolvedIdentity,
            oneLiner: isPaused ? WidgetDailyCopy.pausedOneLinerZh : guidance.headline,
            yiJiHeadline: yiHeadline,
            scoreCategories: isPaused ? [] : categories,
            isPremium: isPremium,
            publishedAt: formatter.string(from: date),
            isPaused: isPaused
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
