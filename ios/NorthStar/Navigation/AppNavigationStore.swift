import Foundation
import Combine

/// Owns selected-tab state: AppStorage-compatible persistence + deep-link routing.
///
/// Inject `UserDefaults` in tests; production uses `.standard`.
@MainActor
final class AppNavigationStore: ObservableObject {
    @Published var selectedTab: AppTab {
        didSet {
            defaults.set(selectedTab.rawValue, forKey: AppTab.persistenceKey)
        }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let raw = defaults.object(forKey: AppTab.persistenceKey) as? Int
        self.selectedTab = AppTab.restored(rawValue: raw)
    }

    /// Apply a deep-link URL; returns `true` when a tab was selected.
    @discardableResult
    func open(url: URL) -> Bool {
        guard let tab = AppTab.from(url: url) else { return false }
        selectedTab = tab
        return true
    }

    /// Re-read persisted selection (e.g. after process restore checks in tests).
    func reloadFromPersistence() {
        let raw = defaults.object(forKey: AppTab.persistenceKey) as? Int
        selectedTab = AppTab.restored(rawValue: raw)
    }
}
