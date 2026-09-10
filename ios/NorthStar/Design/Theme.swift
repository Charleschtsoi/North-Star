import SwiftUI
import UIKit

extension Color {
    /// Product Spec §4.1 水墨 tokens — Asset Catalog names with RGB fallback.
    static let northStarInk = DesignTokenColor.named("Ink", fallback: DesignTokenRGB.ink)
    static let northStarInkElevated = Color(red: 34 / 255, green: 34 / 255, blue: 34 / 255)
    static let northStarVoid = Color(red: 12 / 255, green: 12 / 255, blue: 12 / 255)
    static let northStarCinnabar = DesignTokenColor.named("Cinnabar", fallback: DesignTokenRGB.cinnabar)
    static let northStarGold = DesignTokenColor.named("Gold", fallback: DesignTokenRGB.gold)
    static let northStarParchment = DesignTokenColor.named("Parchment", fallback: DesignTokenRGB.parchment)
}

/// Resolves Asset Catalog color or exact Spec §4.1 RGB.
enum DesignTokenColor {
    static func named(_ name: String, fallback: Color) -> Color {
        if UIColor(named: name, in: .main, compatibleWith: nil) != nil {
            return Color(name, bundle: .main)
        }
        return fallback
    }
}

/// Exact RGB literals for Spec §4.1 (mirrors Asset Catalog).
enum DesignTokenRGB {
    static let ink = Color(red: 26 / 255, green: 26 / 255, blue: 26 / 255) // #1A1A1A
    static let cinnabar = Color(red: 196 / 255, green: 30 / 255, blue: 58 / 255) // #C41E3A
    static let gold = Color(red: 212 / 255, green: 175 / 255, blue: 55 / 255) // #D4AF37
    static let parchment = Color(red: 245 / 255, green: 240 / 255, blue: 232 / 255) // #F5F0E8
}

/// Typography tokens — 思源宋體 / Noto Serif CJK headings · 蘋方 / PingFang body · 篆書 decorative.
enum NorthStarType {
    /// PostScript names (bundle Noto Serif CJK when shipping; PingFang is system on iOS).
    static let headingFontName = "NotoSerifCJKtc-SemiBold"
    static let bodyFontName = "PingFangTC-Regular"
    static let bodyMediumFontName = "PingFangTC-Medium"
    static let sealScriptFontName = "STZhongsong"

    /// Editorial display — 思源宋體 / Noto Serif CJK with serif system fallback.
    static func display(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        if UIFont(name: headingFontName, size: size) != nil {
            return .custom(headingFontName, size: size)
        }
        return .system(size: size, weight: weight, design: .serif)
    }

    /// Body — 蘋方 / PingFang TC with default system fallback.
    static func body(_ size: CGFloat = 17, weight: Font.Weight = .regular) -> Font {
        let name = weight == .regular ? bodyFontName : bodyMediumFontName
        if UIFont(name: name, size: size) != nil {
            return .custom(name, size: size)
        }
        return .system(size: size, weight: weight, design: .default)
    }

    static func caption(_ size: CGFloat = 13) -> Font {
        body(size, weight: .medium)
    }

    /// Decorative 篆書-adjacent — Zhong Song / serif seal feel for brand marks only.
    static func seal(_ size: CGFloat) -> Font {
        if UIFont(name: sealScriptFontName, size: size) != nil {
            return .custom(sealScriptFontName, size: size)
        }
        return .system(size: size, weight: .medium, design: .serif)
    }

    /// Snapshot of font family contracts for unit tests.
    static var fontContract: [String: String] {
        [
            "heading": headingFontName,
            "body": bodyFontName,
            "seal": sealScriptFontName,
        ]
    }
}

/// Full-bleed ink-stone / 宣紙 atmosphere (not a flat fill).
struct InkWashBackground: View {
    var accent: Color = .northStarCinnabar
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = InkPalette.resolve(colorScheme: colorScheme)
        ZStack {
            palette.canvas.ignoresSafeArea()
            if colorScheme == .light {
                lightWash
            } else {
                darkWash
            }
            RadialGradient(
                colors: [accent.opacity(colorScheme == .light ? 0.10 : 0.16), .clear],
                center: UnitPoint(x: 0.85, y: 0.08),
                startRadius: 10,
                endRadius: 380
            )
            .ignoresSafeArea()
            RadialGradient(
                colors: [Color.northStarGold.opacity(colorScheme == .light ? 0.08 : 0.06), .clear],
                center: UnitPoint(x: 0.1, y: 0.75),
                startRadius: 4,
                endRadius: 280
            )
            .ignoresSafeArea()
        }
        .accessibilityIdentifier("design.inkWashBackground")
    }

    private var darkWash: some View {
        LinearGradient(
            colors: [
                Color.northStarInk.opacity(0.0),
                Color.northStarInk,
                Color.northStarVoid,
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    /// Light mode — ink calligraphy wash on 宣紙 cream.
    private var lightWash: some View {
        LinearGradient(
            colors: [
                Color.northStarParchment,
                Color.northStarParchment.opacity(0.92),
                Color.northStarInk.opacity(0.06),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

// MARK: - Shared Style modifiers

struct NorthStarPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(NorthStarType.body(17, weight: .semibold))
            .foregroundStyle(Color.northStarParchment)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Color.northStarCinnabar.opacity(configuration.isPressed ? 0.85 : 1))
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Secondary outline — parchment / ink hairline with gold hover feel.
struct NorthStarSecondaryButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        let palette = InkPalette.resolve(colorScheme: colorScheme)
        configuration.label
            .font(NorthStarType.body(16, weight: .medium))
            .foregroundStyle(palette.primaryText)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .overlay(
                RoundedRectangle(cornerRadius: 2)
                    .stroke(Color.northStarGold.opacity(configuration.isPressed ? 0.55 : 0.35), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// Heading text style bound to 水墨 display type tokens.
struct NorthStarDisplayStyle: ViewModifier {
    var size: CGFloat = 34
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .font(NorthStarType.display(size))
            .foregroundStyle(InkPalette.resolve(colorScheme: colorScheme).primaryText)
    }
}

struct NorthStarBodyStyle: ViewModifier {
    var size: CGFloat = 17
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .font(NorthStarType.body(size))
            .foregroundStyle(InkPalette.resolve(colorScheme: colorScheme).primaryText)
    }
}

extension View {
    func northStarDisplay(_ size: CGFloat = 34) -> some View {
        modifier(NorthStarDisplayStyle(size: size))
    }

    func northStarBody(_ size: CGFloat = 17) -> some View {
        modifier(NorthStarBodyStyle(size: size))
    }
}
