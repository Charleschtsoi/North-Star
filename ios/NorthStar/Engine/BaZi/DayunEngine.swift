import Foundation

/// On-device 大運 / 流年 / 流月 timeline for interactive 命盤 (NS-28).
///
/// Classical 子平 direction: 陽男陰女順行 · 陰男陽女逆行.
/// 起運 age ≈ days to adjacent 節 / 3. Full golden suite lives in NS-11;
/// this module is the UI-ready deterministic slice.
enum DayunEngine {
    /// One 10-year 大運 decade.
    struct Decade: Equatable, Identifiable, Sendable {
        let index: Int
        let pillar: GanZhi
        /// Inclusive start age (years).
        let startAge: Int
        /// Inclusive end age (years).
        let endAge: Int
        /// Approximate civil year when the decade opens.
        let startYear: Int

        var id: Int { index }
        var labelZh: String { pillar.label }
        var ageRangeZh: String { "\(startAge)–\(endAge)歲" }
    }

    /// One 流年 within a decade.
    struct Annual: Equatable, Identifiable, Sendable {
        let year: Int
        let pillar: GanZhi
        var id: Int { year }
        var labelZh: String { pillar.label }
    }

    /// One 流月 under a selected 流年 (寅起十二月).
    struct Monthly: Equatable, Identifiable, Sendable {
        let monthIndex: Int // 0 = 寅月 … 11 = 丑月
        let pillar: GanZhi
        var id: Int { monthIndex }
        var branchZh: String { pillar.branch }
        var labelZh: String { pillar.label }
        var monthNameZh: String {
            let names = ["寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥", "子", "丑"]
            return "\(names[monthIndex])月"
        }
    }

    struct Timeline: Equatable, Sendable {
        let forward: Bool
        let startAgeYears: Double
        let decades: [Decade]
        let birthYear: Int
        let gender: String

        var directionZh: String { forward ? "順行" : "逆行" }

        /// Decade that contains `ageYears` (or last if past end).
        func decadeIndex(containingAge ageYears: Int) -> Int? {
            guard !decades.isEmpty else { return nil }
            if let hit = decades.firstIndex(where: { ageYears >= $0.startAge && ageYears <= $0.endAge }) {
                return hit
            }
            if ageYears < decades[0].startAge { return 0 }
            return decades.count - 1
        }
    }

    /// Build 大運 sequence from natal month pillar + gender + birth civil date.
    static func timeline(
        natal: NatalBaZi,
        gender: String,
        birthYear: Int,
        birthMonth: Int,
        birthDay: Int,
        birthHour: Int = 12,
        birthMinute: Int = 0,
        decadeCount: Int = 8,
        referenceAgeYears: Int? = nil
    ) -> Timeline {
        let yearStemYang = isYangStem(natal.yearStem)
        let male = gender.lowercased().hasPrefix("m") || gender == "男"
        let forward = (male && yearStemYang) || (!male && !yearStemYang)

        let startAge = qiYunAgeYears(
            forward: forward,
            year: birthYear,
            month: birthMonth,
            day: birthDay,
            hour: birthHour,
            minute: birthMinute
        )

        guard let month = ganZhi(fromLabel: natal.monthLabel) else {
            return Timeline(forward: forward, startAgeYears: startAge, decades: [], birthYear: birthYear, gender: gender)
        }

        let startAgeInt = max(0, Int(startAge.rounded()))
        var decades: [Decade] = []
        for i in 0..<decadeCount {
            let step = forward ? (i + 1) : -(i + 1)
            let pillar = stepSexagenary(month, by: step)
            let age0 = startAgeInt + i * 10
            let age1 = age0 + 9
            let year0 = birthYear + age0
            decades.append(
                Decade(index: i, pillar: pillar, startAge: age0, endAge: age1, startYear: year0)
            )
        }

        _ = referenceAgeYears
        return Timeline(
            forward: forward,
            startAgeYears: startAge,
            decades: decades,
            birthYear: birthYear,
            gender: gender
        )
    }

    /// 流年 pillars for a decade (10 civil years).
    static func annuals(for decade: Decade) -> [Annual] {
        (0..<10).map { offset in
            let y = decade.startYear + offset
            let pillar = GanZhi.fromSexagenaryIndex((y - 4) % 60)
            return Annual(year: y, pillar: pillar)
        }
    }

    /// 流月 for a 流年 — 五虎遁 from year stem, 寅起.
    static func monthlies(for annual: Annual) -> [Monthly] {
        let yinStem = BaZiCatalog.yearStemToYinMonthStem[annual.pillar.stemIndex] ?? 0
        return (0..<12).map { offset in
            let branch = (2 + offset) % 12 // 寅=2
            let stem = (yinStem + offset) % 10
            return Monthly(monthIndex: offset, pillar: GanZhi(stemIndex: stem, branchIndex: branch))
        }
    }

    // MARK: - Internals

    static func isYangStem(_ stem: String) -> Bool {
        guard let idx = GanZhi.stemsZh.firstIndex(of: stem) else { return true }
        return idx % 2 == 0
    }

    static func ganZhi(fromLabel label: String) -> GanZhi? {
        guard label.count >= 2,
              let s = label.first.map(String.init),
              let b = label.last.map(String.init),
              let si = GanZhi.stemsZh.firstIndex(of: s),
              let bi = GanZhi.branchesZh.firstIndex(of: b)
        else { return nil }
        return GanZhi(stemIndex: si, branchIndex: bi)
    }

    static func stepSexagenary(_ base: GanZhi, by delta: Int) -> GanZhi {
        GanZhi.fromSexagenaryIndex(base.sexagenaryIndex + delta)
    }

    /// Days to next (順) or previous (逆) 節 ÷ 3 → 起運歲數.
    static func qiYunAgeYears(
        forward: Bool,
        year: Int,
        month: Int,
        day: Int,
        hour: Int,
        minute: Int
    ) -> Double {
        let birthMin = JieQiCalendar.beijingMinutes(
            year: year, month: month, day: day, hour: hour, minute: minute
        )
        guard let adjacent = adjacentJieMinutes(forward: forward, around: birthMin) else {
            return 1.0
        }
        let daySpan = abs(Double(adjacent - birthMin)) / (60.0 * 24.0)
        let years = daySpan / 3.0
        return max(0.1, min(years, 12.0))
    }

    /// Next or previous month-opening 節 (indexes in `BaZiCatalog.jieToBranch`).
    static func adjacentJieMinutes(forward: Bool, around probe: Int) -> Int? {
        let minutes = JieQiTableData.minutesSince1900
        let indexes = JieQiTableData.indexes
        let jieSet = Set(BaZiCatalog.jieToBranch.keys)

        if forward {
            for i in 0..<minutes.count {
                let m = Int(minutes[i])
                if m <= probe { continue }
                if jieSet.contains(Int(indexes[i])) { return m }
            }
        } else {
            for i in stride(from: minutes.count - 1, through: 0, by: -1) {
                let m = Int(minutes[i])
                if m >= probe { continue }
                if jieSet.contains(Int(indexes[i])) { return m }
            }
        }
        return nil
    }
}
