import Foundation
import SwiftData

/// Local SwiftData profile — birth fields for guest onboarding (NS-22 slice).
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
    var cityId: String
    var cityNameZh: String
    var latitude: Double
    var longitude: Double
    var timezoneName: String
    var hasCompletedOnboarding: Bool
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
        cityId: String = BirthCity.default.id,
        cityNameZh: String = BirthCity.default.nameZh,
        latitude: Double = BirthCity.default.latitude,
        longitude: Double = BirthCity.default.longitude,
        timezoneName: String = BirthCity.default.timezoneName,
        hasCompletedOnboarding: Bool = false,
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
        self.cityId = cityId
        self.cityNameZh = cityNameZh
        self.latitude = latitude
        self.longitude = longitude
        self.timezoneName = timezoneName
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.cachedChartJSON = cachedChartJSON
        self.cachedNatalJSON = cachedNatalJSON
    }

    func apply(city: BirthCity) {
        cityId = city.id
        cityNameZh = city.nameZh
        latitude = city.latitude
        longitude = city.longitude
        timezoneName = city.timezoneName
    }

    func makeGenerateRequest() -> ChartGenerateRequest {
        ChartGenerateRequest(
            calendar: "solar",
            year: birthYear,
            month: birthMonth,
            day: birthDay,
            hour: birthHour,
            minute: birthMinute,
            gender: gender,
            latitude: latitude,
            longitude: longitude,
            timezoneName: timezoneName,
            isLeap: false,
            sihuaSchool: "zhongzhou",
            displayName: displayName.isEmpty ? nil : displayName
        )
    }
}
