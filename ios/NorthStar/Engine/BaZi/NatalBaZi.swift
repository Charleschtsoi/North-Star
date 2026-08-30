import Foundation

/// Offline natal 八字 snapshot from birthday fields (NS-72).
struct NatalBaZi: Equatable, Sendable, Codable {
    var yearLabel: String
    var monthLabel: String
    var dayLabel: String
    var hourLabel: String
    var dayMasterStem: String
    var dayMasterElementZh: String
    var dayMasterLabelZh: String
    var identitySummary: String
    var approximatedTime: Bool
    var algorithm: String

    var pillarLabels: PillarLabels {
        PillarLabels(year: yearLabel, month: monthLabel, day: dayLabel, hour: hourLabel)
    }

    /// First character of a 干支 label (天干).
    var yearStem: String { Self.stem(of: yearLabel) }
    var monthStem: String { Self.stem(of: monthLabel) }
    var dayBranch: String { Self.branch(of: dayLabel) }
    var monthBranch: String { Self.branch(of: monthLabel) }
    var yearBranch: String { Self.branch(of: yearLabel) }
    var hourStem: String { Self.stem(of: hourLabel) }
    var hourBranch: String { Self.branch(of: hourLabel) }

    private static func stem(of label: String) -> String {
        guard let first = label.first else { return "" }
        return String(first)
    }

    private static func branch(of label: String) -> String {
        guard let last = label.last else { return "" }
        return String(last)
    }
}

enum NatalBaZiCaster {
    /// Cast natal pillars fully offline from profile birth fields.
    static func cast(from profile: LocalUserProfile) -> NatalBaZi? {
        cast(
            year: profile.birthYear,
            month: profile.birthMonth,
            day: profile.birthDay,
            hour: profile.birthHour,
            minute: profile.birthMinute,
            latitude: profile.latitude,
            longitude: profile.longitude,
            timezoneName: profile.timezoneName,
            gender: profile.gender,
            displayName: profile.displayName
        )
    }

    static func cast(
        year: Int,
        month: Int,
        day: Int,
        hour: Int,
        minute: Int,
        latitude: Double,
        longitude: Double,
        timezoneName: String,
        gender: String,
        displayName: String = "",
        approximatedTime: Bool = false
    ) -> NatalBaZi? {
        let tst = TrueSolarTime.correct(
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute,
            latitude: latitude,
            longitude: longitude,
            timezoneName: timezoneName
        )
        guard let pillars = FourPillarsCalculator.compute(beijing: tst.trueSolar) else {
            return nil
        }
        let stem = pillars.dayMaster
        let element = pillars.day.stemElement
        let dayMasterLabel = "\(stem)\(element)"
        // displayName / gender reserved for profile context; identity is 日主 · 命宮 only (NS-26).
        _ = (displayName, gender)
        return NatalBaZi(
            yearLabel: pillars.year.label,
            monthLabel: pillars.month.label,
            dayLabel: pillars.day.label,
            hourLabel: pillars.hour.label,
            dayMasterStem: stem,
            dayMasterElementZh: element,
            dayMasterLabelZh: dayMasterLabel,
            // Offline: 日主 ready; 命宮 placeholder until dual chart sync (NS-26).
            identitySummary: DualIdentitySummary.format(
                dayMaster: dayMasterLabel,
                mingGongStars: []
            ),
            approximatedTime: approximatedTime,
            algorithm: "on-device TST + 节气 table + JDN day pillar (parity with engine/bazi)"
        )
    }

    /// Prefer cached API dual-chart natal when present; else on-device cast.
    static func resolve(for profile: LocalUserProfile, cachedChart: DualChartResponse? = nil) -> NatalBaZi? {
        if let chart = cachedChart {
            let dm = chart.bazi.dayMaster
            let labels = chart.bazi.labels
            return NatalBaZi(
                yearLabel: labels.year,
                monthLabel: labels.month,
                dayLabel: labels.day,
                hourLabel: labels.hour,
                dayMasterStem: dm.stem,
                dayMasterElementZh: dm.elementZh,
                dayMasterLabelZh: dm.labelZh,
                identitySummary: chart.identity.summary,
                approximatedTime: false,
                algorithm: "cached dual chart"
            )
        }
        if let data = profile.cachedNatalJSON,
           let natal = try? JSONDecoder().decode(NatalBaZi.self, from: data) {
            return natal
        }
        return cast(from: profile)
    }

    static func persist(_ natal: NatalBaZi, onto profile: LocalUserProfile) {
        profile.cachedNatalJSON = try? JSONEncoder().encode(natal)
    }
}
