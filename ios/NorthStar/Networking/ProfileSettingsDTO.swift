import Foundation

/// Remote profile settings payload (NS-37) — locale + appearance.
struct ProfileSettingsRequest: Encodable, Sendable {
    let locale: String
    let appearance: String
}

struct ProfileSettingsResponse: Decodable, Equatable, Sendable {
    let locale: String
    let appearance: String
}
