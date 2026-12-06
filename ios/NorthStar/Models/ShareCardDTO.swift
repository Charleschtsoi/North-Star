import Foundation
import CoreGraphics

/// Request body for ``POST /share/cards`` (NS-46).
///
/// Only ``displayName`` may identify the person — never birth date, city, email.
struct ShareCardRequestBody: Encodable, Equatable {
    var displayName: String
    var headline: String
    /// Optional weather band text (NS-131) — empty on the meter-off default.
    var body: String
    var identityLine: String
    var cardKind: String
    /// Explicit optional agency band; when non-empty preferred over ``body``.
    var weatherLabel: String = ""

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
        case headline
        case body
        case identityLine = "identity_line"
        case cardKind = "card_kind"
        case weatherLabel = "weather_label"
    }
}

/// Response from share-card generation (S3 / CDN URL).
struct ShareCardResponseDTO: Decodable, Equatable {
    var cardId: String
    var s3Key: String
    var imageUrl: String
    var width: Int
    var height: Int
    var aspectRatio: String
    var storageBackend: String
    var displayName: String
    var cardKind: String

    enum CodingKeys: String, CodingKey {
        case cardId = "card_id"
        case s3Key = "s3_key"
        case imageUrl = "image_url"
        case width
        case height
        case aspectRatio = "aspect_ratio"
        case storageBackend = "storage_backend"
        case displayName = "display_name"
        case cardKind = "card_kind"
    }
}

/// Instagram Stories canvas constants (9:16).
enum ShareCardLayout {
    /// Stories-friendly pixel size used by the backend renderer.
    static let pixelWidth = 1080
    static let pixelHeight = 1920
    /// Width / height.
    static let aspectRatio: CGFloat = CGFloat(pixelWidth) / CGFloat(pixelHeight)
    static let aspectRatioLabel = "9:16"

    /// Keys that must never be encoded into a share request (AC4).
    static let bannedPIIKeys: Set<String> = [
        "birth_date", "birth_time", "birth_city", "city", "email",
        "phone", "lat", "lng", "latitude", "longitude", "apple_sub",
    ]
}
