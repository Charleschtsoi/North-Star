import SwiftUI

/// Color-coded 五行 tokens for 八字 pillar glyphs (NS-28 / Spec §4.1).
enum WuXingColors {
    /// Ordered 木火土金水 for radar axes.
    static let orderZh = ["木", "火", "土", "金", "水"]

    /// Soft elemental ink for stems/branches on dark 水墨.
    static func color(forElementZh element: String) -> Color {
        switch element {
        case "木":
            return Color(red: 0.42, green: 0.62, blue: 0.48) // muted pine
        case "火":
            return Color.northStarCinnabar
        case "土":
            return Color.northStarGold
        case "金":
            return Color(red: 0.86, green: 0.84, blue: 0.78) // cool metal sheen
        case "水":
            return Color(red: 0.45, green: 0.58, blue: 0.72) // ink-stone blue
        default:
            return Color.northStarParchment
        }
    }

    static func color(forStemZh stem: String) -> Color {
        guard let idx = GanZhi.stemsZh.firstIndex(of: stem) else {
            return .northStarParchment
        }
        return color(forElementZh: GanZhi.stemElementsZh[idx])
    }

    static func color(forBranchZh branch: String) -> Color {
        guard let idx = GanZhi.branchesZh.firstIndex(of: branch) else {
            return .northStarParchment
        }
        return color(forElementZh: GanZhi.branchElementsZh[idx])
    }

    static func elementZh(ofStem stem: String) -> String {
        guard let idx = GanZhi.stemsZh.firstIndex(of: stem) else { return "" }
        return GanZhi.stemElementsZh[idx]
    }

    static func elementZh(ofBranch branch: String) -> String {
        guard let idx = GanZhi.branchesZh.firstIndex(of: branch) else { return "" }
        return GanZhi.branchElementsZh[idx]
    }
}
