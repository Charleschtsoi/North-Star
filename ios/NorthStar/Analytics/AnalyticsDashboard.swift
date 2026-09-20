import Foundation

/// Declarative dashboard specs for Product Spec §9 success metrics (NS-50).
///
/// Mirrored in `docs/analytics/core_funnel_dashboard.json` for Mixpanel / Amplitude
/// operators. Metrics are computed from the core funnel events — no extra client
/// instrumentation beyond `AnalyticsEvent.coreFunnel`.
struct AnalyticsDashboard: Equatable, Sendable {
    struct Metric: Equatable, Sendable, Identifiable {
        let id: String
        let title: String
        let titleZh: String
        let formula: String
        let primaryEvents: [String]
    }

    let id: String
    let title: String
    let titleZh: String
    let metrics: [Metric]

    /// Canonical growth dashboard: D7 retention, DAU/MAU, dual-toggle usage.
    static let coreGrowth = AnalyticsDashboard(
        id: "northstar_core_growth",
        title: "NorthStar Core Growth",
        titleZh: "北辰核心成長儀表板",
        metrics: [
            Metric(
                id: "d7_retention",
                title: "D7 Retention",
                titleZh: "七日留存",
                formula: "users with daily_open on day 7 / users with signup (cohort)",
                primaryEvents: [
                    AnalyticsEvent.signup.rawValue,
                    AnalyticsEvent.dailyOpen.rawValue,
                ]
            ),
            Metric(
                id: "dau_mau",
                title: "DAU / MAU",
                titleZh: "日活／月活比",
                formula: "unique distinct_id with any event today / unique distinct_id in last 28 days",
                primaryEvents: AnalyticsEvent.coreFunnel.map(\.rawValue)
            ),
            Metric(
                id: "dual_toggle_usage",
                title: "Dual-toggle usage (八字 + 紫微)",
                titleZh: "雙盤切換使用率",
                formula: "users who fired both chart_view_bazi and chart_view_ziwei within 7d / active users",
                primaryEvents: [
                    AnalyticsEvent.chartViewBazi.rawValue,
                    AnalyticsEvent.chartViewZiwei.rawValue,
                ]
            ),
        ]
    )

    /// All dashboards shipped with NS-50.
    static let all: [AnalyticsDashboard] = [.coreGrowth]

    /// Metric ids required by the acceptance criterion.
    static let requiredMetricIds: [String] = [
        "d7_retention",
        "dau_mau",
        "dual_toggle_usage",
    ]

    /// Encode to the same shape as `docs/analytics/core_funnel_dashboard.json`.
    func asDictionary() -> [String: Any] {
        [
            "id": id,
            "title": title,
            "title_zh": titleZh,
            "provider": "mixpanel",
            "metrics": metrics.map { metric in
                [
                    "id": metric.id,
                    "title": metric.title,
                    "title_zh": metric.titleZh,
                    "formula": metric.formula,
                    "primary_events": metric.primaryEvents,
                ] as [String: Any]
            },
        ]
    }
}
