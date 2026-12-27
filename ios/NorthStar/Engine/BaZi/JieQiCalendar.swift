import Foundation

/// Month-opening 节 lookup from embedded sxtwl table (NS-06 / NS-72).
///
/// Also exposes all-24 節氣 boundaries for retention (NS-152): 中氣 are placed
/// at the midpoint between adjacent 节 from the **same** NS-06 table — not a
/// second hand-authored calendar.
enum JieQiCalendar {
    /// 寿星 index 0…23 — Traditional Chinese names (NS-06).
    static let namesZh: [String] = [
        "冬至", "小寒", "大寒", "立春", "雨水", "驚蟄",
        "春分", "清明", "穀雨", "立夏", "小滿", "芒種",
        "夏至", "小暑", "大暑", "立秋", "處暑", "白露",
        "秋分", "寒露", "霜降", "立冬", "小雪", "大雪",
    ]

    struct Jie: Equatable, Sendable {
        let index: Int
        let minutesSince1900: Int
    }

    /// Any of the 24 節氣 (节 or approximate 中氣) for retention / display.
    struct SolarTermBoundary: Equatable, Sendable {
        let index: Int
        let minutesSince1900: Int
        let nameZh: String
        /// Stable invite key: civil Beijing date of boundary + index.
        let termId: String

        var isJie: Bool { index % 2 == 1 }
    }

    /// Opening 节 at or before Beijing wall `components`.
    static func monthOpeningJie(year: Int, month: Int, day: Int, hour: Int, minute: Int) -> Jie? {
        let probe = beijingMinutes(year: year, month: month, day: day, hour: hour, minute: minute)
        return monthOpeningJie(minutesSince1900: probe)
    }

    /// Opening 节 at or before absolute Beijing minutes-since-1900.
    static func monthOpeningJie(minutesSince1900 probe: Int) -> Jie? {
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

    /// Most recent of the 24 節氣 at or before ``date`` (NS-152).
    ///
    /// 中氣 use the midpoint between surrounding 节 from ``JieQiTableData``
    /// (same sxtwl source as NS-06) — sufficient for soft re-invite timing;
    /// 八字 month pillars still use ``monthOpeningJie`` only.
    static func currentSolarTerm(
        at date: Date,
        calendar: Calendar = .current
    ) -> SolarTermBoundary? {
        let comps = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: date
        )
        guard let y = comps.year, let m = comps.month, let d = comps.day else { return nil }
        let h = comps.hour ?? 12
        let mi = comps.minute ?? 0
        let probe = beijingMinutes(year: y, month: m, day: d, hour: h, minute: mi)
        return currentSolarTerm(minutesSince1900: probe)
    }

    static func currentSolarTerm(minutesSince1900 probe: Int) -> SolarTermBoundary? {
        let minutes = JieQiTableData.minutesSince1900
        let indexes = JieQiTableData.indexes
        guard minutes.count >= 2 else { return nil }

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
        guard let jieIdx = best else { return nil }
        let jieMinutes = Int(minutes[jieIdx])
        let jieIndex = Int(indexes[jieIdx])

        // Next 节 → midpoint ≈ 中氣 between them.
        if jieIdx + 1 < minutes.count {
            let nextMinutes = Int(minutes[jieIdx + 1])
            let midpoint = jieMinutes + (nextMinutes - jieMinutes) / 2
            if probe >= midpoint {
                let zhongIndex = (jieIndex + 1) % 24
                return makeBoundary(index: zhongIndex, minutesSince1900: midpoint)
            }
        }
        return makeBoundary(index: jieIndex, minutesSince1900: jieMinutes)
    }

    static func nameZh(index: Int) -> String {
        guard (0..<namesZh.count).contains(index) else { return "節氣" }
        return namesZh[index]
    }

    private static func makeBoundary(index: Int, minutesSince1900: Int) -> SolarTermBoundary {
        let name = nameZh(index: index)
        let day = beijingCivilDate(minutesSince1900: minutesSince1900)
        let termId = "\(day)#\(index)"
        return SolarTermBoundary(
            index: index,
            minutesSince1900: minutesSince1900,
            nameZh: name,
            termId: termId
        )
    }

    /// Beijing wall civil date for minutes-since-1900-01-01 00:00.
    static func beijingCivilDate(minutesSince1900: Int) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let epoch = DateComponents(calendar: cal, year: 1900, month: 1, day: 1, hour: 0, minute: 0)
        guard let e = cal.date(from: epoch),
              let t = cal.date(byAdding: .minute, value: minutesSince1900, to: e)
        else { return "1900-01-01" }
        let c = cal.dateComponents([.year, .month, .day], from: t)
        return String(format: "%04d-%02d-%02d", c.year ?? 1900, c.month ?? 1, c.day ?? 1)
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
