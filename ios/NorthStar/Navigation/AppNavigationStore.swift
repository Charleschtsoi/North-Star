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

    /// Seconds to suppress NS-77 morning land after a deep-link / widget / notification open.
    static let externalDestinationSuppressionSeconds: TimeInterval = 3

    private let defaults: UserDefaults
    /// Wall-clock deadline while deep-link destinations win over daypart default (NS-77).
    private var suppressDaypartLandingUntil: Date?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let raw = defaults.object(forKey: AppTab.persistenceKey) as? Int
        self.selectedTab = AppTab.restored(rawValue: raw)
    }

    /// Apply a deep-link URL; returns `true` when a tab was selected.
    ///
    /// Marks an external destination so NS-77 morning daypart land does not fight
    /// notification / widget / universal-link routing.
    @discardableResult
    func open(url: URL) -> Bool {
        guard let tab = AppTab.from(url: url) else { return false }
        selectedTab = tab
        noteExternalDestination()
        return true
    }

    /// Record that this activation arrived via deep link / notification / widget.
    func noteExternalDestination(
        now: Date = Date(),
        suppressFor: TimeInterval = AppNavigationStore.externalDestinationSuppressionSeconds
    ) {
        suppressDaypartLandingUntil = now.addingTimeInterval(suppressFor)
    }

    /// Whether daypart landing should yield to an external destination right now.
    func hasActiveExternalDestination(now: Date = Date()) -> Bool {
        guard let until = suppressDaypartLandingUntil else { return false }
        return now < until
    }

    /// Consume the external-destination suppression flag for one cold-open evaluation.
    ///
    /// Returns `true` when a recent deep-link should win (and clears the window).
    @discardableResult
    func consumeExternalDestinationSuppression(now: Date = Date()) -> Bool {
        guard hasActiveExternalDestination(now: now) else {
            suppressDaypartLandingUntil = nil
            return false
        }
        suppressDaypartLandingUntil = nil
        return true
    }

    /// Re-read persisted selection (e.g. after process restore checks in tests).
    func reloadFromPersistence() {
        let raw = defaults.object(forKey: AppTab.persistenceKey) as? Int
        selectedTab = AppTab.restored(rawValue: raw)
    }
}
