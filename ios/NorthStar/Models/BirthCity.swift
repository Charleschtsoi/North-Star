import Foundation

/// Curated birth cities with lat/lng for 真太陽時 (NS-22 / NS-137 searchable offline list).
struct BirthCity: Identifiable, Hashable, Sendable {
    let id: String
    let nameZh: String
    let nameEn: String
    let latitude: Double
    let longitude: Double
    let timezoneName: String

    var subtitle: String { "\(nameEn) · \(timezoneName)" }

    /// Honest unknown sentinel — not a birth site; pairs with ``BirthPlacePrecisionKind.unknown``.
    var isUnknown: Bool { id == Self.unknown.id }

    /// Unknown / skipped place — UI never treats placeholder coords as a chosen city.
    static let unknown = BirthCity(
        id: "unknown",
        nameZh: "不詳",
        nameEn: "Unknown",
        latitude: BirthPlaceHonestyPolicy.enginePlaceholderLatitude,
        longitude: BirthPlaceHonestyPolicy.enginePlaceholderLongitude,
        timezoneName: BirthPlaceHonestyPolicy.enginePlaceholderTimezone
    )

    /// Offline MVP curated list (TW / HK / MO / CN majors + regional hubs).
    static let presets: [BirthCity] = [
        .init(id: "hk", nameZh: "香港", nameEn: "Hong Kong", latitude: 22.3193, longitude: 114.1694, timezoneName: "Asia/Hong_Kong"),
        .init(id: "tp", nameZh: "台北", nameEn: "Taipei", latitude: 25.0330, longitude: 121.5654, timezoneName: "Asia/Taipei"),
        .init(id: "tc", nameZh: "台中", nameEn: "Taichung", latitude: 24.1477, longitude: 120.6736, timezoneName: "Asia/Taipei"),
        .init(id: "tn", nameZh: "台南", nameEn: "Tainan", latitude: 22.9997, longitude: 120.2270, timezoneName: "Asia/Taipei"),
        .init(id: "kh", nameZh: "高雄", nameEn: "Kaohsiung", latitude: 22.6273, longitude: 120.3014, timezoneName: "Asia/Taipei"),
        .init(id: "hc", nameZh: "新竹", nameEn: "Hsinchu", latitude: 24.8138, longitude: 120.9675, timezoneName: "Asia/Taipei"),
        .init(id: "mc", nameZh: "澳門", nameEn: "Macau", latitude: 22.1987, longitude: 113.5439, timezoneName: "Asia/Macau"),
        .init(id: "sg", nameZh: "新加坡", nameEn: "Singapore", latitude: 1.3521, longitude: 103.8198, timezoneName: "Asia/Singapore"),
        .init(id: "kl", nameZh: "吉隆坡", nameEn: "Kuala Lumpur", latitude: 3.1390, longitude: 101.6869, timezoneName: "Asia/Kuala_Lumpur"),
        .init(id: "sh", nameZh: "上海", nameEn: "Shanghai", latitude: 31.2304, longitude: 121.4737, timezoneName: "Asia/Shanghai"),
        .init(id: "bj", nameZh: "北京", nameEn: "Beijing", latitude: 39.9042, longitude: 116.4074, timezoneName: "Asia/Shanghai"),
        .init(id: "gz", nameZh: "廣州", nameEn: "Guangzhou", latitude: 23.1291, longitude: 113.2644, timezoneName: "Asia/Shanghai"),
        .init(id: "sz", nameZh: "深圳", nameEn: "Shenzhen", latitude: 22.5431, longitude: 114.0579, timezoneName: "Asia/Shanghai"),
        .init(id: "cd", nameZh: "成都", nameEn: "Chengdu", latitude: 30.5728, longitude: 104.0668, timezoneName: "Asia/Shanghai"),
        .init(id: "hz", nameZh: "杭州", nameEn: "Hangzhou", latitude: 30.2741, longitude: 120.1551, timezoneName: "Asia/Shanghai"),
        .init(id: "nj", nameZh: "南京", nameEn: "Nanjing", latitude: 32.0603, longitude: 118.7969, timezoneName: "Asia/Shanghai"),
        .init(id: "cq", nameZh: "重慶", nameEn: "Chongqing", latitude: 29.5630, longitude: 106.5516, timezoneName: "Asia/Shanghai"),
        .init(id: "wh", nameZh: "武漢", nameEn: "Wuhan", latitude: 30.5928, longitude: 114.3055, timezoneName: "Asia/Shanghai"),
        .init(id: "xa", nameZh: "西安", nameEn: "Xi'an", latitude: 34.3416, longitude: 108.9398, timezoneName: "Asia/Shanghai"),
        .init(id: "xm", nameZh: "廈門", nameEn: "Xiamen", latitude: 24.4798, longitude: 118.0894, timezoneName: "Asia/Shanghai"),
        .init(id: "fz", nameZh: "福州", nameEn: "Fuzhou", latitude: 26.0745, longitude: 119.2965, timezoneName: "Asia/Shanghai"),
    ]

    /// Searchable curated cities (excludes the unknown sentinel).
    static var searchablePresets: [BirthCity] { presets }

    /// Legacy default for Profile hydrate when cityId is missing — prefer explicit pick in onboarding.
    static var `default`: BirthCity { presets[0] }

    /// Case-insensitive match on 中文 / English name (empty query → all searchable).
    static func search(_ query: String, in cities: [BirthCity] = searchablePresets) -> [BirthCity] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return cities }
        let needle = trimmed.lowercased()
        return cities.filter { city in
            city.nameZh.localizedCaseInsensitiveContains(trimmed)
                || city.nameEn.lowercased().contains(needle)
                || city.timezoneName.lowercased().contains(needle)
        }
    }

    /// Nearest curated city by haversine distance (optional GPS fill — NS-137).
    static func nearest(
        latitude: Double,
        longitude: Double,
        in cities: [BirthCity] = searchablePresets
    ) -> BirthCity {
        guard let first = cities.first else { return .unknown }
        return cities.min { a, b in
            haversineKm(lat1: latitude, lon1: longitude, lat2: a.latitude, lon2: a.longitude)
                < haversineKm(lat1: latitude, lon1: longitude, lat2: b.latitude, lon2: b.longitude)
        } ?? first
    }

    private static func haversineKm(
        lat1: Double,
        lon1: Double,
        lat2: Double,
        lon2: Double
    ) -> Double {
        let r = 6371.0
        let dLat = (lat2 - lat1) * .pi / 180
        let dLon = (lon2 - lon1) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1 * .pi / 180) * cos(lat2 * .pi / 180)
            * sin(dLon / 2) * sin(dLon / 2)
        return 2 * r * asin(min(1, sqrt(a)))
    }
}
