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
        selected = system
    }

    /// Whether the current selection matches the given system.
    func isSelected(_ system: ChartSystem) -> Bool {
        selected == system
    }
}
