import Combine
import Foundation
import SwiftUI

/// App-level language + appearance + 四化派別 preferences (NS-37 / NS-48).
///
/// Defaults: Traditional Chinese (`zh-TW`) + dark mode + 中州派 —
/// Product Spec §3.3 / §5.5 / F9.
@MainActor
final class AppPreferencesStore: ObservableObject {
    enum Language: String, CaseIterable, Identifiable {
        case zhHant = "zh-TW"
        case en = "en"

        var id: String { rawValue }

        var labelZh: String {
            switch self {
            case .zhHant: return "繁體中文"
            case .en: return "English（預覽）"
            }
        }

        var labelEn: String {
            switch self {
            case .zhHant: return "Traditional Chinese"
            case .en: return "English (stub)"
            }
        }
    }

    enum Appearance: String, CaseIterable, Identifiable {
        case dark
        case light

        var id: String { rawValue }

        var labelZh: String {
            switch self {
            case .dark: return "深色"
            case .light: return "淺色"
            }
        }

        var colorScheme: ColorScheme {
            switch self {
            case .dark: return .dark
            case .light: return .light
            }
        }
    }

    /// 四化派別 — Product Spec §5.5 (NS-48).
    enum SihuaSchool: String, CaseIterable, Identifiable {
        case zhongzhou
        case sanhe
        case custom

        var id: String { rawValue }

        var labelZh: String {
            switch self {
            case .zhongzhou: return "中州派"
            case .sanhe: return "三合派"
            case .custom: return "自訂"
            }
        }

        var detailZh: String {
            switch self {
            case .zhongzhou: return "預設 · 最常用祿權科忌表"
            case .sanhe: return "戊／庚／壬化科與中州派不同"
            case .custom: return "手動指定每干祿權科忌"
            }
        }
    }

    private enum Keys {
        static let language = "northstar.prefs.language"
        static let appearance = "northstar.prefs.appearance"
        static let sihuaSchool = "northstar.prefs.sihuaSchool"
        static let sihuaCustomTable = "northstar.prefs.sihuaCustomTable"
    }

    private let defaults: UserDefaults

    @Published var language: Language {
        didSet { defaults.set(language.rawValue, forKey: Keys.language) }
    }

    @Published var appearance: Appearance {
        didSet { defaults.set(appearance.rawValue, forKey: Keys.appearance) }
    }

    @Published var sihuaSchool: SihuaSchool {
        didSet {
            defaults.set(sihuaSchool.rawValue, forKey: Keys.sihuaSchool)
            if sihuaSchool == .custom, sihuaCustomTable.isEmpty {
                sihuaCustomTable = Self.defaultCustomTable()
            }
        }
    }

    /// Stem → {lu,quan,ke,ji} star names (Traditional Chinese).
    @Published var sihuaCustomTable: [String: [String: String]] {
        didSet { persistCustomTable() }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let languageRaw = defaults.string(forKey: Keys.language) ?? Language.zhHant.rawValue
        self.language = Language(rawValue: languageRaw) ?? .zhHant
        let appearanceRaw = defaults.string(forKey: Keys.appearance) ?? Appearance.dark.rawValue
        self.appearance = Appearance(rawValue: appearanceRaw) ?? .dark
        let schoolRaw = defaults.string(forKey: Keys.sihuaSchool) ?? SihuaSchool.zhongzhou.rawValue
        self.sihuaSchool = SihuaSchool(rawValue: schoolRaw) ?? .zhongzhou
        if let data = defaults.data(forKey: Keys.sihuaCustomTable),
           let decoded = try? JSONDecoder().decode([String: [String: String]].self, from: data) {
            self.sihuaCustomTable = decoded
        } else {
            self.sihuaCustomTable = Self.defaultCustomTable()
        }
    }

    /// Localized chrome helper — English is a stub secondary path (NS-37).
    func text(zh: String, en: String) -> String {
        language == .en ? en : zh
    }

    /// 中州派 seed table for 「自訂」 mapping (matches backend `default_custom_table`).
    static func defaultCustomTable() -> [String: [String: String]] {
        [
            "甲": ["lu": "廉貞", "quan": "破軍", "ke": "武曲", "ji": "太陽"],
            "乙": ["lu": "天機", "quan": "天梁", "ke": "紫微", "ji": "太陰"],
            "丙": ["lu": "天同", "quan": "天機", "ke": "文昌", "ji": "廉貞"],
            "丁": ["lu": "太陰", "quan": "天同", "ke": "天機", "ji": "巨門"],
            "戊": ["lu": "貪狼", "quan": "太陰", "ke": "右弼", "ji": "天機"],
            "己": ["lu": "武曲", "quan": "貪狼", "ke": "天梁", "ji": "文曲"],
            "庚": ["lu": "太陽", "quan": "武曲", "ke": "太陰", "ji": "天同"],
            "辛": ["lu": "巨門", "quan": "太陽", "ke": "文曲", "ji": "文昌"],
            "壬": ["lu": "天梁", "quan": "紫微", "ke": "左輔", "ji": "武曲"],
            "癸": ["lu": "破軍", "quan": "巨門", "ke": "太陰", "ji": "貪狼"],
        ]
    }

    /// Stars selectable in the custom mapping UI.
    static let mappableStarsZh: [String] = [
        "紫微", "天機", "太陽", "武曲", "天同", "廉貞",
        "天府", "太陰", "貪狼", "巨門", "天相", "天梁", "七殺", "破軍",
        "文昌", "文曲", "左輔", "右弼",
    ]

    static let stemsZh: [String] = [
        "甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸",
    ]

    static let kindKeys: [(key: String, labelZh: String)] = [
        ("lu", "化祿"),
        ("quan", "化權"),
        ("ke", "化科"),
        ("ji", "化忌"),
    ]

    private func persistCustomTable() {
        if let data = try? JSONEncoder().encode(sihuaCustomTable) {
            defaults.set(data, forKey: Keys.sihuaCustomTable)
        }
    }
}
