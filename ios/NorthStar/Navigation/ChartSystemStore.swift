import Foundation
import Combine

/// Session-scoped 八字 / 紫微 selection for the 命盤 tab (NS-27).
///
/// Persists for the lifetime of the app process (tab switches, sheet dismissals)
/// but intentionally does **not** write to `UserDefaults` — Spec AC is
/// "state persists within session," not across cold relaunch.
@MainActor
final class ChartSystemStore: ObservableObject {
    @Published var selected: ChartSystem

    /// Default landing system on a fresh session.
    static let sessionDefault: ChartSystem = .bazi

    init(selected: ChartSystem = ChartSystemStore.sessionDefault) {
        self.selected = selected
    }

    /// Select a system (call site may wrap in `withAnimation`).
    func select(_ system: ChartSystem) {
        let changed = selected != system
        selected = system
        // NS-50 — dual-toggle funnel (八字 / 紫微).
        if changed {
            AnalyticsService.shared.trackChartView(system: system)
        }
    }

    /// Emit a chart_view_* for the current selection (命盤 tab land).
    func trackCurrentChartView() {
        AnalyticsService.shared.trackChartView(system: selected)
    }

    /// Whether the current selection matches the given system.
    func isSelected(_ system: ChartSystem) -> Bool {
        selected == system
    }
}
