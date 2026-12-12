import Foundation
import SwiftData

/// Local SwiftData profile — birth fields for guest onboarding (NS-22).
@Model
final class LocalUserProfile {
    @Attribute(.unique) var id: UUID
    var displayName: String
    var createdAt: Date
    var gender: String
    var birthYear: Int
    var birthMonth: Int
    var birthDay: Int
    var birthHour: Int
    var birthMinute: Int
    /// ``solar`` or ``lunar`` (西曆 / 農曆).
    var calendarKind: String
    /// 閏月 when ``calendarKind == lunar``.
    var isLeapMonth: Bool
    /// ``exact`` | ``shichen`` | ``unknown``.
    var birthTimePrecision: String
    var cityId: String
    var cityNameZh: String
    var latitude: Double
    var longitude: Double
    var timezoneName: String
    /// ``exact`` | ``approx`` | ``unknown`` — birth place precision for 真太陽時 (NS-137).
    var birthPlacePrecision: String
    var hasCompletedOnboarding: Bool
    /// Primary "self" chart vs additional saved people (NS-37).
    var isPrimary: Bool
    /// Relationship / display label — e.g. 自己、母親、朋友 (NS-37).
    var relationshipLabel: String
    /// Cached dual-chart JSON for offline reopen (best-effort).
    var cachedChartJSON: Data?
    /// Cached on-device natal 八字 (NS-72); daily guidance never requires API.
    var cachedNatalJSON: Data?

    init(
        id: UUID = UUID(),
        displayName: String = "",
        createdAt: Date = .now,
        gender: String = "female",
        birthYear: Int = 1990,
        birthMonth: Int = 1,
        birthDay: Int = 1,
        birthHour: Int = 12,
        birthMinute: Int = 0,
        calendarKind: String = BirthCalendarKind.solar.rawValue,
        isLeapMonth: Bool = false,
        birthTimePrecision: String = BirthTimePrecisionKind.shichen.rawValue,
        cityId: String = BirthCity.unknown.id,
        cityNameZh: String = BirthCity.unknown.nameZh,
        latitude: Double = BirthPlaceHonestyPolicy.enginePlaceholderLatitude,
        longitude: Double = BirthPlaceHonestyPolicy.enginePlaceholderLongitude,
        timezoneName: String = BirthPlaceHonestyPolicy.enginePlaceholderTimezone,
        birthPlacePrecision: String = BirthPlacePrecisionKind.unknown.rawValue,
        hasCompletedOnboarding: Bool = false,
        isPrimary: Bool = true,
        relationshipLabel: String = "自己",
        cachedChartJSON: Data? = nil,
        cachedNatalJSON: Data? = nil
    ) {
        self.id = id
        self.displayName = displayName
        self.createdAt = createdAt
        self.gender = gender
        self.birthYear = birthYear
        self.birthMonth = birthMonth
        self.birthDay = birthDay
        self.birthHour = birthHour
        self.birthMinute = birthMinute
        self.calendarKind = calendarKind
        self.isLeapMonth = isLeapMonth
        self.birthTimePrecision = birthTimePrecision
        self.cityId = cityId
        self.cityNameZh = cityNameZh
        self.latitude = latitude
        self.longitude = longitude
        self.timezoneName = timezoneName
        self.birthPlacePrecision = birthPlacePrecision
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.isPrimary = isPrimary
        self.relationshipLabel = relationshipLabel
        self.cachedChartJSON = cachedChartJSON
        self.cachedNatalJSON = cachedNatalJSON
    }

    /// Stable list title for Profile multi-chart picker.
    var chartListTitle: String {
        let name = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty {
            return relationshipLabel
        }
        if relationshipLabel == "自己" || relationshipLabel.isEmpty {
            return name
        }
        return "\(relationshipLabel) · \(name)"
    }

    func apply(city: BirthCity, placePrecision: BirthPlacePrecisionKind = .exact) {
        cityId = city.id
        cityNameZh = city.nameZh
        let coords = BirthPlaceHonestyPolicy.engineCoordinates(
            precision: placePrecision,
            city: city
        )
        latitude = coords.latitude
        longitude = coords.longitude
        timezoneName = coords.timezoneName
        birthPlacePrecision = placePrecision.rawValue
        if placePrecision == .unknown {
            cityId = BirthCity.unknown.id
            cityNameZh = BirthCity.unknown.nameZh
        }
    }

    /// Build chart generate payload using the user's 四化派別 preference (NS-48).
    ///
    /// When ``sihuaSchool`` is omitted, reads `UserDefaults` key
    /// `northstar.prefs.sihuaSchool` (same store as ``AppPreferencesStore``).
    func makeGenerateRequest(
        sihuaSchool: String? = nil,
        sihuaCustomTable: [String: [String: String]]? = nil
    ) -> ChartGenerateRequest {
        let school = sihuaSchool
            ?? UserDefaults.standard.string(forKey: "northstar.prefs.sihuaSchool")
            ?? "zhongzhou"
        var custom = sihuaCustomTable
        if custom == nil, school == "custom" {
            if let data = UserDefaults.standard.data(forKey: "northstar.prefs.sihuaCustomTable"),
               let decoded = try? JSONDecoder().decode(
                   [String: [String: String]].self, from: data
               ) {
                custom = decoded
            } else {
                custom = AppPreferencesStore.defaultCustomTable()
            }
        }
        if school != "custom" {
            custom = nil
        }
        return ChartGenerateRequest(
            calendar: calendarKind,
            year: birthYear,
            month: birthMonth,
            day: birthDay,
            hour: birthHour,
            minute: birthMinute,
            gender: gender,
            latitude: latitude,
            longitude: longitude,
            timezoneName: timezoneName,
            isLeap: isLeapMonth,
            sihuaSchool: school,
            sihuaCustomTable: custom,
            displayName: displayName.isEmpty ? nil : displayName
        )
    }
}
