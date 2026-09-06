import Combine
import Foundation
import SwiftData

/// Tracks which saved chart/profile is active across 命盤 / 每日 / 我的 (NS-37).
@MainActor
final class ActiveProfileStore: ObservableObject {
    private enum Keys {
        static let activeID = "northstar.activeProfileID"
    }

    private let defaults: UserDefaults

    @Published var activeProfileID: UUID? {
        didSet {
            if let activeProfileID {
                defaults.set(activeProfileID.uuidString, forKey: Keys.activeID)
            } else {
                defaults.removeObject(forKey: Keys.activeID)
            }
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let raw = defaults.string(forKey: Keys.activeID), let id = UUID(uuidString: raw) {
            self.activeProfileID = id
        } else {
            self.activeProfileID = nil
        }
    }

    /// Resolve the active profile from a SwiftData query result.
    /// Falls back to primary / first onboarded profile and persists the choice.
    func resolve(from profiles: [LocalUserProfile]) -> LocalUserProfile? {
        let onboarded = profiles.filter(\.hasCompletedOnboarding)
        guard !onboarded.isEmpty else { return nil }

        if let activeProfileID,
           let match = onboarded.first(where: { $0.id == activeProfileID }) {
            return match
        }

        let primary = onboarded.first(where: \.isPrimary) ?? onboarded.first
        if let primary, activeProfileID != primary.id {
            activeProfileID = primary.id
        }
        return primary
    }

    func select(_ profile: LocalUserProfile) {
        activeProfileID = profile.id
    }
}
