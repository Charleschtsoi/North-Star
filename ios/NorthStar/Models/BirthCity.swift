import Foundation

/// Curated birth cities for onboarding (full search lands later).
struct BirthCity: Identifiable, Hashable, Sendable {
    let id: String
    let nameZh: String
    let nameEn: String
    let latitude: Double
    let longitude: Double
    let timezoneName: String

    var subtitle: String { "\(nameEn) · \(timezoneName)" }

    static let presets: [BirthCity] = [
        .init(id: "hk", nameZh: "香港", nameEn: "Hong Kong", latitude: 22.3193, longitude: 114.1694, timezoneName: "Asia/Hong_Kong"),
        .init(id: "tp", nameZh: "台北", nameEn: "Taipei", latitude: 25.0330, longitude: 121.5654, timezoneName: "Asia/Taipei"),
        .init(id: "sg", nameZh: "新加坡", nameEn: "Singapore", latitude: 1.3521, longitude: 103.8198, timezoneName: "Asia/Singapore"),
        .init(id: "kl", nameZh: "吉隆坡", nameEn: "Kuala Lumpur", latitude: 3.1390, longitude: 101.6869, timezoneName: "Asia/Kuala_Lumpur"),
        .init(id: "sh", nameZh: "上海", nameEn: "Shanghai", latitude: 31.2304, longitude: 121.4737, timezoneName: "Asia/Shanghai"),
        .init(id: "gz", nameZh: "廣州", nameEn: "Guangzhou", latitude: 23.1291, longitude: 113.2644, timezoneName: "Asia/Shanghai"),
    ]

    static var `default`: BirthCity { presets[0] }
}
