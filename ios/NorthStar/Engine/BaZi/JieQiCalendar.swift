import Foundation

/// Month-opening 节 lookup from embedded sxtwl table (NS-06 / NS-72).
enum JieQiCalendar {
    struct Jie: Equatable, Sendable {
        let index: Int
        let minutesSince1900: Int
    }

    /// Opening 节 at or before Beijing wall `components`.
    static func monthOpeningJie(year: Int, month: Int, day: Int, hour: Int, minute: Int) -> Jie? {
        let probe = beijingMinutes(year: year, month: month, day: day, hour: hour, minute: minute)
        let minutes = JieQiTableData.minutesSince1900
        let indexes = JieQiTableData.indexes
        guard !minutes.isEmpty else { return nil }

        var lo = 0
        var hi = minutes.count - 1
        var best: Int?
        while lo <= hi {
            let mid = (lo + hi) / 2
            if minutes[mid] <= Int32(probe) {
                best = mid
                lo = mid + 1
            } else {
                hi = mid - 1
            }
        }
        guard let idx = best else { return nil }
        return Jie(index: Int(indexes[idx]), minutesSince1900: Int(minutes[idx]))
    }

    static func beijingMinutes(year: Int, month: Int, day: Int, hour: Int, minute: Int) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let epoch = DateComponents(calendar: cal, year: 1900, month: 1, day: 1, hour: 0, minute: 0)
        let target = DateComponents(calendar: cal, year: year, month: month, day: day, hour: hour, minute: minute)
        guard let e = cal.date(from: epoch), let t = cal.date(from: target) else { return 0 }
        return Int(t.timeIntervalSince(e) / 60.0)
    }
}
