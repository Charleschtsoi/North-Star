import Foundation

/// Curated birth cities with lat/lng for 真太陽時 (NS-22 search).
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
        .init(id: "tc", nameZh: "台中", nameEn: "Taichung", latitude: 24.1477, longitude: 120.6736, timezoneName: "Asia/Taipei"),
        .init(id: "kh", nameZh: "高雄", nameEn: "Kaohsiung", latitude: 22.6273, longitude: 120.3014, timezoneName: "Asia/Taipei"),
        .init(id: "sg", nameZh: "新加坡", nameEn: "Singapore", latitude: 1.3521, longitude: 103.8198, timezoneName: "Asia/Singapore"),
        .init(id: "kl", nameZh: "吉隆坡", nameEn: "Kuala Lumpur", latitude: 3.1390, longitude: 101.6869, timezoneName: "Asia/Kuala_Lumpur"),
        .init(id: "sh", nameZh: "上海", nameEn: "Shanghai", latitude: 31.2304, longitude: 121.4737, timezoneName: "Asia/Shanghai"),
        .init(id: "bj", nameZh: "北京", nameEn: "Beijing", latitude: 39.9042, longitude: 116.4074, timezoneName: "Asia/Shanghai"),
        .init(id: "gz", nameZh: "廣州", nameEn: "Guangzhou", latitude: 23.1291, longitude: 113.2644, timezoneName: "Asia/Shanghai"),
        .init(id: "sz", nameZh: "深圳", nameEn: "Shenzhen", latitude: 22.5431, longitude: 114.0579, timezoneName: "Asia/Shanghai"),
        .init(id: "cd", nameZh: "成都", nameEn: "Chengdu", latitude: 30.5728, longitude: 104.0668, timezoneName: "Asia/Shanghai"),
        .init(id: "mc", nameZh: "澳門", nameEn: "Macau", latitude: 22.1987, longitude: 113.5439, timezoneName: "Asia/Macau"),
    ]

    static var `default`: BirthCity { presets[0] }

    /// Case-insensitive match on 中文 / English name (empty query → all).
    static func search(_ query: String, in cities: [BirthCity] = presets) -> [BirthCity] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return cities }
        let needle = trimmed.lowercased()
        return cities.filter { city in
            city.nameZh.localizedCaseInsensitiveContains(trimmed)
                || city.nameEn.lowercased().contains(needle)
                || city.timezoneName.lowercased().contains(needle)
        }
    }
}
