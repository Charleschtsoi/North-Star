import Foundation

/// 十神 relative to 日主 (NS-10 / NS-73).
enum TenGods {
    private static let produces: [String: String] = [
        "木": "火", "火": "土", "土": "金", "金": "水", "水": "木",
    ]
    private static let controls: [String: String] = [
        "木": "土", "土": "水", "水": "火", "火": "金", "金": "木",
    ]

    static func name(dayMasterStem: String, otherStem: String) -> String {
        guard
            let dmIdx = GanZhi.stemsZh.firstIndex(of: dayMasterStem),
            let stIdx = GanZhi.stemsZh.firstIndex(of: otherStem)
        else { return "比肩" }

        let dmEl = GanZhi.stemElementsZh[dmIdx]
        let stEl = GanZhi.stemElementsZh[stIdx]
        let samePolarity = (dmIdx % 2 == 0) == (stIdx % 2 == 0)

        if stEl == dmEl {
            return samePolarity ? "比肩" : "劫財"
        }
        if produces[dmEl] == stEl {
            return samePolarity ? "食神" : "傷官"
        }
        if controls[dmEl] == stEl {
            return samePolarity ? "偏財" : "正財"
        }
        if controls[stEl] == dmEl {
            return samePolarity ? "七殺" : "正官"
        }
        if produces[stEl] == dmEl {
            return samePolarity ? "偏印" : "正印"
        }
        return "比肩"
    }

    static func group(of tenGod: String) -> String {
        switch tenGod {
        case "比肩", "劫財": return "比劫"
        case "食神", "傷官": return "食傷"
        case "偏財", "正財": return "財才"
        case "七殺", "正官": return "官殺"
        case "偏印", "正印": return "印綬"
        default: return "比劫"
        }
    }
}
