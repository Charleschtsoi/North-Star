import Foundation

/// On-device 四柱 from corrected Beijing wall time (NS-09 / NS-72).
enum FourPillarsCalculator {
    struct Pillars: Equatable, Sendable {
        let year: GanZhi
        let month: GanZhi
        let day: GanZhi
        let hour: GanZhi

        var labels: (year: String, month: String, day: String, hour: String) {
            (year.label, month.label, day.label, hour.label)
        }

        var dayMaster: String { day.stem }
    }

    /// Gregorian JDN (noon-based integer) for civil Y-M-D.
    static func julianDayNumber(year: Int, month: Int, day: Int) -> Int {
        let a = (14 - month) / 12
        let y2 = year + 4800 - a
        let m2 = month + 12 * a - 3
        return day + (153 * m2 + 2) / 5 + 365 * y2 + y2 / 4 - y2 / 100 + y2 / 400 - 32045
    }

    /// Day pillar via JDN — calibrated to sxtwl (`(jdn + 49) % 60`).
    static func dayGanZhi(year: Int, month: Int, day: Int) -> GanZhi {
        let idx = (julianDayNumber(year: year, month: month, day: day) + 49) % 60
        return GanZhi.fromSexagenaryIndex(idx)
    }

    static func hourBranchIndex(hour: Int, minute: Int) -> Int {
        let total = hour * 60 + minute
        let shifted = (total + 60) % (24 * 60)
        return shifted / 120
    }

    static func hourGanZhi(dayStemIndex: Int, hour: Int, minute: Int) -> GanZhi {
        let branch = hourBranchIndex(hour: hour, minute: minute)
        let ziStem = BaZiCatalog.dayStemToZiHourStem[dayStemIndex] ?? 0
        let stem = (ziStem + branch) % 10
        return GanZhi(stemIndex: stem, branchIndex: branch)
    }

    /// Compute pillars from Beijing-wall true solar components.
    static func compute(beijing: DateComponents) -> Pillars? {
        guard
            let y = beijing.year,
            let m = beijing.month,
            let d = beijing.day,
            let h = beijing.hour,
            let mi = beijing.minute
        else { return nil }

        guard let jie = JieQiCalendar.monthOpeningJie(year: y, month: m, day: d, hour: h, minute: mi) else {
            return nil
        }

        // Solar year: before 立春 → previous civil year for 年柱.
        let lichun = JieQiCalendar.monthOpeningJie(year: y, month: 2, day: 10, hour: 12, minute: 0)
        // More precise: if opening jie before this year's 立春, year is y-1.
        let solarYear: Int = {
            // Find 立春 of civil year y in table by probing Feb 5 noon; if instant < that 立春, year-1.
            if let lichunJie = findLiChun(civilYear: y),
               JieQiCalendar.beijingMinutes(year: y, month: m, day: d, hour: h, minute: mi) < lichunJie.minutesSince1900 {
                return y - 1
            }
            return y
        }()
        _ = lichun

        let yearGZ = GanZhi.fromSexagenaryIndex((solarYear - 4) % 60)
        guard let monthBranch = BaZiCatalog.jieToBranch[jie.index] else { return nil }
        let yinStem = BaZiCatalog.yearStemToYinMonthStem[yearGZ.stemIndex] ?? 0
        let offset = (monthBranch - 2 + 12) % 12
        let monthStem = (yinStem + offset) % 10
        let monthGZ = GanZhi(stemIndex: monthStem, branchIndex: monthBranch)

        let dayGZ = dayGanZhi(year: y, month: m, day: d)
        let hourGZ = hourGanZhi(dayStemIndex: dayGZ.stemIndex, hour: h, minute: mi)

        return Pillars(year: yearGZ, month: monthGZ, day: dayGZ, hour: hourGZ)
    }

    private static func findLiChun(civilYear: Int) -> JieQiCalendar.Jie? {
        // 立春 is index 3; search entries near early February of civilYear.
        let minutes = JieQiTableData.minutesSince1900
        let indexes = JieQiTableData.indexes
        let start = JieQiCalendar.beijingMinutes(year: civilYear, month: 1, day: 15, hour: 0, minute: 0)
        let end = JieQiCalendar.beijingMinutes(year: civilYear, month: 2, day: 20, hour: 23, minute: 59)
        for i in 0..<minutes.count {
            let m = Int(minutes[i])
            if m < start { continue }
            if m > end { break }
            if indexes[i] == 3 {
                return JieQiCalendar.Jie(index: 3, minutesSince1900: m)
            }
        }
        return nil
    }
}
