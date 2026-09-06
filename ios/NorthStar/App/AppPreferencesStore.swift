import Combine
import Foundation
import SwiftUI

/// App-level language + appearance preferences (NS-37).
///
/// Defaults: Traditional Chinese (`zh-TW`) + dark mode — Product Spec §3.3 / F9.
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

    private enum Keys {
        static let language = "northstar.prefs.language"
        static let appearance = "northstar.prefs.appearance"
    }

    private let defaults: UserDefaults

    @Published var language: Language {
        didSet { defaults.set(language.rawValue, forKey: Keys.language) }
    }

    @Published var appearance: Appearance {
        didSet { defaults.set(appearance.rawValue, forKey: Keys.appearance) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let languageRaw = defaults.string(forKey: Keys.language) ?? Language.zhHant.rawValue
        self.language = Language(rawValue: languageRaw) ?? .zhHant
        let appearanceRaw = defaults.string(forKey: Keys.appearance) ?? Appearance.dark.rawValue
        self.appearance = Appearance(rawValue: appearanceRaw) ?? .dark
    }

    /// Localized chrome helper — English is a stub secondary path (NS-37).
    func text(zh: String, en: String) -> String {
        language == .en ? en : zh
    }
}
