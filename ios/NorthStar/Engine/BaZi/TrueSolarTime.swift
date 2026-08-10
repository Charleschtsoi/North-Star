import Foundation

/// 真太陽時 correction (NS-07 / NS-72) — longitude + NOAA Equation of Time.
enum TrueSolarTime {
    private static let minutesPerDegree = 4.0
    private static let degreesPerHour = 15.0

    struct Result: Equatable, Sendable {
        let trueSolar: DateComponents
        let totalOffsetMinutes: Double
    }

    /// Correct civil wall time in `timezoneName` (standard offset, no DST).
    static func correct(
        year: Int,
        month: Int,
        day: Int,
        hour: Int,
        minute: Int,
        latitude: Double,
        longitude: Double,
        timezoneName: String
    ) -> Result {
        let stdHours = standardUTCOffsetHours(timezoneName: timezoneName, year: year, month: month, day: day)
        let meridian = stdHours * degreesPerHour
        let longOffset = minutesPerDegree * (longitude - meridian)
        let eot = equationOfTimeMinutes(year: year, month: month, day: day)
        let total = longOffset + eot

        // Interpret civil as wall clock on fixed standard offset, then apply TST minutes.
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: Int(stdHours * 3600)) ?? TimeZone(identifier: "UTC")!

        var civil = DateComponents(
            calendar: cal,
            timeZone: cal.timeZone,
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute,
            second: 0
        )
        guard let civilDate = cal.date(from: civil) else {
            return Result(
                trueSolar: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute),
                totalOffsetMinutes: total
            )
        }
        let corrected = civilDate.addingTimeInterval(total * 60)
        // Express TST on Beijing wall for pillar math (八字 uses 北京時間 boundaries).
        var beijing = Calendar(identifier: .gregorian)
        beijing.timeZone = TimeZone(identifier: "Asia/Shanghai")
            ?? TimeZone(secondsFromGMT: 8 * 3600)!
        let parts = beijing.dateComponents([.year, .month, .day, .hour, .minute, .second], from: corrected)
        return Result(trueSolar: parts, totalOffsetMinutes: total)
    }

    /// Prefer standard (non-DST) offset; fall back to +8 for common East Asia zones.
    static func standardUTCOffsetHours(timezoneName: String, year: Int, month: Int, day: Int) -> Double {
        guard let tz = TimeZone(identifier: timezoneName) else { return 8 }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let comps = DateComponents(calendar: cal, timeZone: tz, year: year, month: month, day: day, hour: 12)
        guard let date = cal.date(from: comps) else { return 8 }
        let seconds = tz.secondsFromGMT(for: date)
        // Strip DST if present.
        let isDST = tz.isDaylightSavingTime(for: date)
        let dst = isDST ? tz.daylightSavingTimeOffset(for: date) : 0
        return Double(seconds - Int(dst)) / 3600.0
    }

    static func equationOfTimeMinutes(year: Int, month: Int, day: Int) -> Double {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let comps = DateComponents(calendar: cal, year: year, month: month, day: day)
        guard let date = cal.date(from: comps) else { return 0 }
        let n = cal.ordinality(of: .day, in: .year, for: date) ?? 1
        let gamma = 2.0 * Double.pi / 365.0 * Double(n - 1)
        return 229.18 * (
            0.000075
                + 0.001868 * cos(gamma)
                - 0.032077 * sin(gamma)
                - 0.014615 * cos(2 * gamma)
                - 0.040849 * sin(2 * gamma)
        )
    }
}
