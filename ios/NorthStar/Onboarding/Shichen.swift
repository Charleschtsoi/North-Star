import Foundation

/// 十二時辰 (two-hour Earthly Branch periods) for birth-time capture (NS-22).
struct Shichen: Identifiable, Hashable, Sendable {
    let id: Int
    /// 地支 character, e.g. 「子」.
    let branchZh: String
    /// Inclusive civil-hour start (0–23).
    let startHour: Int
    /// Exclusive civil-hour end (0–24); 24 wraps to 0 for 子.
    let endHourExclusive: Int

    var hourRangeLabelZh: String {
        let end = endHourExclusive == 24 ? 0 : endHourExclusive
        return String(format: "%02d–%02d", startHour % 24, end)
    }

    /// Representative clock hour stored when exact minute is unknown.
    var representativeHour: Int {
        // Use the first hour of the 時辰 window (classical 子 starts at 23).
        startHour % 24
    }

    /// Ordered 子→亥. 子 covers 23:00–01:00.
    static let all: [Shichen] = [
        .init(id: 0, branchZh: "子", startHour: 23, endHourExclusive: 1),
        .init(id: 1, branchZh: "丑", startHour: 1, endHourExclusive: 3),
        .init(id: 2, branchZh: "寅", startHour: 3, endHourExclusive: 5),
        .init(id: 3, branchZh: "卯", startHour: 5, endHourExclusive: 7),
        .init(id: 4, branchZh: "辰", startHour: 7, endHourExclusive: 9),
        .init(id: 5, branchZh: "巳", startHour: 9, endHourExclusive: 11),
        .init(id: 6, branchZh: "午", startHour: 11, endHourExclusive: 13),
        .init(id: 7, branchZh: "未", startHour: 13, endHourExclusive: 15),
        .init(id: 8, branchZh: "申", startHour: 15, endHourExclusive: 17),
        .init(id: 9, branchZh: "酉", startHour: 17, endHourExclusive: 19),
        .init(id: 10, branchZh: "戌", startHour: 19, endHourExclusive: 21),
        .init(id: 11, branchZh: "亥", startHour: 21, endHourExclusive: 23),
    ]

    static func containing(hour: Int) -> Shichen {
        let h = ((hour % 24) + 24) % 24
        if h == 23 || h == 0 { return all[0] }
        return all.first { shichen in
            let start = shichen.startHour
            let end = shichen.endHourExclusive
            if start < end {
                return h >= start && h < end
            }
            return h >= start || h < end
        } ?? all[6]
    }
}

enum BirthCalendarKind: String, CaseIterable, Sendable {
    case solar = "solar"
    case lunar = "lunar"

    var labelZh: String {
        switch self {
        case .solar: return "西曆"
        case .lunar: return "農曆"
        }
    }
}

enum BirthTimePrecisionKind: String, CaseIterable, Sendable {
    case exact = "exact"
    case shichen = "shichen"
    case unknown = "unknown"

    /// Short segmented-control label (NS-108 three-way: 確切 / 時辰 / 不詳).
    var labelZh: String {
        switch self {
        case .exact: return "確切"
        case .shichen: return "時辰"
        case .unknown: return "不詳"
        }
    }

    /// Longer accessibility / detail label.
    var detailLabelZh: String {
        switch self {
        case .exact: return "確切時間"
        case .shichen: return "時辰"
        case .unknown: return "時辰不詳 / 不確定"
        }
    }
}

/// Pure helpers for onboarding validation (unit-tested).
enum OnboardingBirthValidation {
    static let minYear = 1900
    static let maxYear = 2100

    static func isYearInRange(_ year: Int) -> Bool {
        (minYear...maxYear).contains(year)
    }

    static func isGenderSelected(_ gender: String) -> Bool {
        gender == "female" || gender == "male"
    }

    static func clampYear(_ year: Int) -> Int {
        min(max(year, minYear), maxYear)
    }
}
