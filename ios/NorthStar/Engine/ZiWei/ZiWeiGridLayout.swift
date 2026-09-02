import Foundation

/// Traditional 紫微 square layout — outer 12 地支 cells + 2×2 center panel.
///
/// Spec §4.1 / NS-29: “Traditional 4×3 square grid with center info panel”.
/// Visual canvas is 4×4; the ring holds three palaces per side (4×3),
/// with 子 at bottom (north-of-chart convention used by Taiwanese 排盤 apps).
///
/// ```
/// 巳 午 未 申
/// 辰 [中心] 酉
/// 卯 [中心] 戌
/// 寅 丑 子 亥
/// ```
enum ZiWeiGridLayout {
    static let gridSize = 4
    static let centerRowRange = 1...2
    static let centerColRange = 1...2

    /// 地支 order 子=0…亥=11.
    static let branchesZh: [String] = [
        "子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥",
    ]

    /// (row, col) for each branch index on the 4×4 canvas.
    static let branchCells: [(row: Int, col: Int)] = [
        /*子*/ (3, 2),
        /*丑*/ (3, 1),
        /*寅*/ (3, 0),
        /*卯*/ (2, 0),
        /*辰*/ (1, 0),
        /*巳*/ (0, 0),
        /*午*/ (0, 1),
        /*未*/ (0, 2),
        /*申*/ (0, 3),
        /*酉*/ (1, 3),
        /*戌*/ (2, 3),
        /*亥*/ (3, 3),
    ]

    static func branchIndex(for branchZh: String) -> Int? {
        branchesZh.firstIndex(of: branchZh)
    }

    static func cell(forBranchIndex index: Int) -> (row: Int, col: Int)? {
        guard branchesZh.indices.contains(index) else { return nil }
        return branchCells[index]
    }

    static func isCenter(row: Int, col: Int) -> Bool {
        centerRowRange.contains(row) && centerColRange.contains(col)
    }

    /// Map palaces onto branch cells (one palace per 地支).
    static func palaceByBranch(_ palaces: [PalacePayload]) -> [Int: PalacePayload] {
        var map: [Int: PalacePayload] = [:]
        for palace in palaces {
            map[palace.resolvedBranchIndex] = palace
        }
        return map
    }

    /// Opposite palace (對宮) — +6 mod 12 on 地支.
    static func oppositeBranchIndex(_ index: Int) -> Int {
        (index + 6) % 12
    }

    /// 三合 partners for a branch (excluding self).
    static func sanHePartners(of branchIndex: Int) -> [Int] {
        let groups: [[Int]] = [
            [0, 4, 8],   // 申子辰
            [1, 5, 9],   // 巳酉丑
            [2, 6, 10],  // 寅午戌
            [3, 7, 11],  // 亥卯未
        ]
        for group in groups where group.contains(branchIndex) {
            return group.filter { $0 != branchIndex }
        }
        return []
    }
}
