import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Host-app publisher that writes the App Group payload and reloads timelines (NS-62 / NS-110).
enum WidgetDailyPublisher {
    /// Analytics event name for widget taps (NS-50 companion).
    static let analyticsEventName = "widget_tap"

    /// Build + persist a payload from Daily guidance + identity + entitlement.
    ///
    /// Call after Daily generation and again after 「今日已讀」 (`isRead: true`)
    /// so WidgetKit reloads without waiting for midnight.
    @discardableResult
    static func publish(
        guidance: DailyGuidance,
        identity: String?,
        isPremium: Bool,
        date: Date = .now,
        store: WidgetDailyStore = WidgetDailyStore(),
        calendar: Calendar = .current,
        isPaused: Bool = GuidancePauseSettings.isPaused,
        isRead: Bool = false,
        trackAnalytics: Bool = true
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
        let mode = WidgetGlanceModeSettings.load()
        let payload = WidgetDailyPayload(
            calendarDay: day,
            identity: resolvedIdentity,
            oneLiner: isPaused ? WidgetDailyCopy.pausedOneLinerZh : guidance.headline,
            yiJiHeadline: yiHeadline,
            scoreCategories: isPaused ? [] : categories,
            isPremium: isPremium,
            publishedAt: formatter.string(from: date),
            isPaused: isPaused,
            isRead: isPaused ? false : isRead,
            glanceMode: mode
        )
        _ = store.save(payload)
        reloadTimelines()
        if trackAnalytics {
            let face = WidgetDailyBridge.resolveFace(
                payload: payload,
                on: date,
                calendar: calendar,
                glanceMode: mode
            )
            AnalyticsService.shared.trackWidgetFaceRendered(
                mode: mode.rawValue,
                face: face.kind.rawValue,
                calendarDay: day
            )
            switch face.kind {
            case .fresh, .readComplete, .paused, .identityOnly:
                AnalyticsService.shared.trackWidgetFreshnessOk(
                    calendarDay: day,
                    face: face.kind.rawValue
                )
            case .waiting:
                AnalyticsService.shared.trackWidgetStaleWaiting(calendarDay: day)
            }
        }
        return payload
    }

    /// NS-125 — persist glance mode, stamp onto cached payload, reload timelines.
    @discardableResult
    static func setGlanceMode(
        _ mode: WidgetGlanceMode,
        store: WidgetDailyStore = WidgetDailyStore(),
        defaults: UserDefaults? = nil,
        trackAnalytics: Bool = true
    ) -> WidgetGlanceMode {
        let suite = defaults ?? UserDefaults(suiteName: WidgetDailyStore.appGroupID) ?? .standard
        WidgetGlanceModeSettings.save(mode, defaults: suite)
        if var payload = store.load() {
            payload.glanceMode = mode
            _ = store.save(payload)
        }
        reloadTimelines()
        if trackAnalytics {
            AnalyticsService.shared.trackWidgetGlanceModeSet(mode: mode.rawValue)
            let face = WidgetDailyBridge.resolveFace(payload: store.load(), glanceMode: mode)
            AnalyticsService.shared.trackWidgetFaceRendered(
                mode: mode.rawValue,
                face: face.kind.rawValue,
                calendarDay: face.calendarDay
            )
        }
        return mode
    }

    /// Flip 「已讀」 on today's cached payload (or no-op) and reload timelines (NS-110).
    @discardableResult
    static func markRead(
        date: Date = .now,
        store: WidgetDailyStore = WidgetDailyStore(),
        calendar: Calendar = .current
    ) -> WidgetDailyPayload? {
        guard var payload = store.load() else {
            reloadTimelines()
            return nil
        }
        let today = WidgetDailyStore.calendarDay(for: date, calendar: calendar)
        guard payload.calendarDay == today else {
            reloadTimelines()
            return payload
        }
        payload.isRead = true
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
