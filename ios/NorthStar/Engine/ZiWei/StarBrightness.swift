import SwiftUI

/// 星曜亮度 (廟旺得利平不陷) — NS-18 table mirrored for SwiftUI badges (NS-29).
///
/// Prefer API `brightness.level_zh` when present; fall back to this classical
/// 14×12 lookup for majors. MVP 輔/煞 stars have no brightness row.
enum StarBrightness {
    static let levelsZh: [String] = ["廟", "旺", "得", "利", "平", "不", "陷"]

    static let majorStarsZh: [String] = [
        "紫微", "天機", "太陽", "武曲", "天同", "廉貞",
        "天府", "太陰", "貪狼", "巨門", "天相", "天梁", "七殺", "破軍",
    ]

    static let auxiliaryStarsZh: [String] = [
        "左輔", "右弼", "文昌", "文曲", "天魁", "天鉞",
    ]

    static let maleficStarsZh: [String] = [
        "擎羊", "陀羅", "火星", "鈴星", "地空", "地劫",
    ]

    static let mvpAuxMaleficZh: [String] = auxiliaryStarsZh + maleficStarsZh

    /// Classical table (子-first), matching `ziwei_brightness_reference.json`.
    static let tableZh: [String: [String: String]] = [
        "紫微": ["子": "平", "丑": "廟", "寅": "旺", "卯": "旺", "辰": "得", "巳": "旺", "午": "廟", "未": "廟", "申": "旺", "酉": "旺", "戌": "得", "亥": "旺"],
        "天機": ["子": "廟", "丑": "陷", "寅": "得", "卯": "旺", "辰": "利", "巳": "平", "午": "廟", "未": "陷", "申": "得", "酉": "旺", "戌": "利", "亥": "平"],
        "太陽": ["子": "陷", "丑": "不", "寅": "旺", "卯": "廟", "辰": "旺", "巳": "旺", "午": "旺", "未": "得", "申": "得", "酉": "陷", "戌": "不", "亥": "陷"],
        "武曲": ["子": "旺", "丑": "廟", "寅": "得", "卯": "利", "辰": "廟", "巳": "平", "午": "旺", "未": "廟", "申": "得", "酉": "利", "戌": "廟", "亥": "平"],
        "天同": ["子": "旺", "丑": "不", "寅": "利", "卯": "平", "辰": "平", "巳": "廟", "午": "陷", "未": "不", "申": "旺", "酉": "平", "戌": "平", "亥": "廟"],
        "廉貞": ["子": "平", "丑": "利", "寅": "廟", "卯": "平", "辰": "利", "巳": "陷", "午": "平", "未": "利", "申": "廟", "酉": "平", "戌": "利", "亥": "陷"],
        "天府": ["子": "廟", "丑": "廟", "寅": "廟", "卯": "得", "辰": "廟", "巳": "得", "午": "旺", "未": "廟", "申": "得", "酉": "旺", "戌": "廟", "亥": "得"],
        "太陰": ["子": "廟", "丑": "廟", "寅": "旺", "卯": "陷", "辰": "陷", "巳": "陷", "午": "不", "未": "不", "申": "利", "酉": "不", "戌": "旺", "亥": "廟"],
        "貪狼": ["子": "旺", "丑": "廟", "寅": "平", "卯": "利", "辰": "廟", "巳": "陷", "午": "旺", "未": "廟", "申": "平", "酉": "利", "戌": "廟", "亥": "陷"],
        "巨門": ["子": "旺", "丑": "不", "寅": "廟", "卯": "廟", "辰": "陷", "巳": "旺", "午": "旺", "未": "不", "申": "廟", "酉": "廟", "戌": "陷", "亥": "旺"],
        "天相": ["子": "廟", "丑": "廟", "寅": "廟", "卯": "陷", "辰": "得", "巳": "得", "午": "廟", "未": "得", "申": "廟", "酉": "陷", "戌": "得", "亥": "得"],
        "天梁": ["子": "廟", "丑": "旺", "寅": "廟", "卯": "廟", "辰": "廟", "巳": "陷", "午": "廟", "未": "旺", "申": "陷", "酉": "得", "戌": "廟", "亥": "陷"],
        "七殺": ["子": "旺", "丑": "廟", "寅": "廟", "卯": "旺", "辰": "廟", "巳": "平", "午": "旺", "未": "廟", "申": "廟", "酉": "廟", "戌": "廟", "亥": "平"],
        "破軍": ["子": "廟", "丑": "旺", "寅": "得", "卯": "陷", "辰": "旺", "巳": "平", "午": "廟", "未": "旺", "申": "得", "酉": "陷", "戌": "旺", "亥": "平"],
    ]

    static func lookup(starNameZh: String, branchZh: String) -> String? {
        tableZh[starNameZh]?[branchZh]
    }

    /// Spec §4.1 — subtle glow for 廟/旺; muted for 陷.
    static func isGlowing(_ levelZh: String?) -> Bool {
        levelZh == "廟" || levelZh == "旺"
    }

    static func isMuted(_ levelZh: String?) -> Bool {
        levelZh == "陷" || levelZh == "不"
    }

    static func glyphOpacity(for levelZh: String?) -> Double {
        if isMuted(levelZh) { return 0.45 }
        if isGlowing(levelZh) { return 1.0 }
        return 0.88
    }

    static func badgeColor(for levelZh: String?) -> Color {
        switch levelZh {
        case "廟", "旺":
            return .northStarGold
        case "陷", "不":
            return .northStarParchment.opacity(0.35)
        default:
            return .northStarParchment.opacity(0.55)
        }
    }
}
