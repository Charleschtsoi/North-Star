import Foundation
import SwiftData

/// Local SwiftData model — expanded in later auth/onboarding stories.
@Model
final class LocalUserProfile {
    @Attribute(.unique) var id: UUID
    var displayName: String
    var createdAt: Date

    init(id: UUID = UUID(), displayName: String, createdAt: Date = .now) {
        self.id = id
        self.displayName = displayName
        self.createdAt = createdAt
    }
}
