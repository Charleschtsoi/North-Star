import Foundation

/// Remote profile settings payload (NS-37 / NS-48) — locale, appearance, 四化派別.
struct ProfileSettingsRequest: Encodable, Sendable {
    let locale: String
    let appearance: String
    let sihuaSchool: String?
    let sihuaCustomTable: [String: [String: String]]?

    enum CodingKeys: String, CodingKey {
        case locale, appearance
        case sihuaSchool = "sihua_school"
        case sihuaCustomTable = "sihua_custom_table"
    }
}

struct ProfileSettingsResponse: Decodable, Equatable, Sendable {
    let locale: String
    let appearance: String
    let sihuaSchool: String?
    let sihuaCustomTable: [String: [String: String]]?

    enum CodingKeys: String, CodingKey {
        case locale, appearance
        case sihuaSchool = "sihua_school"
        case sihuaCustomTable = "sihua_custom_table"
    }
}
