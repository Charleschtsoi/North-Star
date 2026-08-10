import Foundation

/// Heavenly stem / earthly branch pair (NS-08 / NS-72).
struct GanZhi: Equatable, Hashable, Sendable {
    let stemIndex: Int
    let branchIndex: Int

    static let stemsZh = ["甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸"]
    static let branchesZh = ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]
    static let stemElementsZh = ["木", "木", "火", "火", "土", "土", "金", "金", "水", "水"]
    static let branchElementsZh = ["水", "土", "木", "木", "土", "火", "火", "土", "金", "金", "土", "水"]

    init(stemIndex: Int, branchIndex: Int) {
        precondition((0...9).contains(stemIndex))
        precondition((0...11).contains(branchIndex))
        self.stemIndex = stemIndex
        self.branchIndex = branchIndex
    }

    static func fromSexagenaryIndex(_ index: Int) -> GanZhi {
        let i = ((index % 60) + 60) % 60
        return GanZhi(stemIndex: i % 10, branchIndex: i % 12)
    }

    var stem: String { Self.stemsZh[stemIndex] }
    var branch: String { Self.branchesZh[branchIndex] }
    var label: String { stem + branch }
    var stemElement: String { Self.stemElementsZh[stemIndex] }
    var branchElement: String { Self.branchElementsZh[branchIndex] }

    var sexagenaryIndex: Int {
        for n in 0..<60 where n % 10 == stemIndex && n % 12 == branchIndex {
            return n
        }
        return 0
    }

    var dayMasterLabelZh: String { "\(stem)\(stemElement)" }
}

enum BaZiCatalog {
    /// 五虎遁: year stem → 寅-month stem.
    static let yearStemToYinMonthStem: [Int: Int] = [
        0: 2, 5: 2, 1: 4, 6: 4, 2: 6, 7: 6, 3: 8, 8: 8, 4: 0, 9: 0,
    ]

    /// 五鼠遁: day stem → 子-hour stem.
    static let dayStemToZiHourStem: [Int: Int] = [
        0: 0, 5: 0, 1: 2, 6: 2, 2: 4, 7: 4, 3: 6, 8: 6, 4: 8, 9: 8,
    ]

    /// 节 index → month branch (立春→寅 … 小寒→丑).
    static let jieToBranch: [Int: Int] = [
        3: 2, 5: 3, 7: 4, 9: 5, 11: 6, 13: 7,
        15: 8, 17: 9, 19: 10, 21: 11, 23: 0, 1: 1,
    ]
}
