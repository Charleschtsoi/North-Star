import SwiftUI

/// Canonical 水墨 design tokens (Product Spec §4.1 / NS-41).
///
/// Hex values are the contract for Asset Catalog colorsets and SwiftUI
/// `Color` extensions. Prefer these names over ad-hoc RGB literals.
enum DesignTokens {
    /// 墨黑 — primary ink / surface.
    static let inkHex = "#1A1A1A"
    /// 硃紅 — accent / primary CTA.
    static let cinnabarHex = "#C41E3A"
    /// Gold — highlight / 廟旺 glow.
    static let goldHex = "#D4AF37"
    /// Parchment — 宣紙 cream (light surfaces / body text on dark).
    static let parchmentHex = "#F5F0E8"
    /// Ink-stone void behind dark chrome (elevated black).
    static let voidHex = "#0C0C0C"

    /// Ordered primary palette for snapshot / catalog tests.
    static let primaryHexByName: [String: String] = [
        "ink": inkHex,
        "cinnabar": cinnabarHex,
        "gold": goldHex,
        "parchment": parchmentHex,
        "void": voidHex,
    ]

    /// Asset Catalog colorset names matching Spec §4.1 tokens.
    static let assetCatalogNames = ["Ink", "Cinnabar", "Gold", "Parchment"]

    /// Default appearance — 宣紙 on ink stone (dark).
    static let defaultAppearance = "dark"
}

/// Semantic color roles resolved for dark (default) vs light mode.
enum InkPalette: Equatable {
    case dark
    case light

    /// Canvas behind content (ink stone vs 宣紙).
    var canvas: Color {
        switch self {
        case .dark: return .northStarVoid
        case .light: return .northStarParchment
        }
    }

    /// Primary readable text.
    var primaryText: Color {
        switch self {
        case .dark: return .northStarParchment
        case .light: return .northStarInk
        }
    }

    /// Secondary / muted text.
    var secondaryText: Color {
        switch self {
        case .dark: return .northStarParchment.opacity(0.55)
        case .light: return .northStarInk.opacity(0.55)
        }
    }

    /// Accent for CTAs and selected chrome.
    var accent: Color { .northStarCinnabar }

    /// Gold highlight (廟/旺, brand spark).
    var highlight: Color { .northStarGold }

    static func resolve(colorScheme: ColorScheme) -> InkPalette {
        colorScheme == .light ? .light : .dark
    }
}
