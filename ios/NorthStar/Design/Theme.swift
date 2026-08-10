import SwiftUI

extension Color {
    /// Product Spec §4.1 水墨 tokens
    static let northStarInk = Color(red: 26 / 255, green: 26 / 255, blue: 26 / 255) // #1A1A1A
    static let northStarInkElevated = Color(red: 34 / 255, green: 34 / 255, blue: 34 / 255)
    static let northStarVoid = Color(red: 12 / 255, green: 12 / 255, blue: 12 / 255)
    static let northStarCinnabar = Color(red: 196 / 255, green: 30 / 255, blue: 58 / 255) // #C41E3A
    static let northStarGold = Color(red: 212 / 255, green: 175 / 255, blue: 55 / 255) // #D4AF37
    static let northStarParchment = Color(red: 245 / 255, green: 240 / 255, blue: 232 / 255) // #F5F0E8
}

enum NorthStarType {
    /// Editorial display — Co-Star scale, 水墨 serif.
    static func display(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static func body(_ size: CGFloat = 17, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    static func caption(_ size: CGFloat = 13) -> Font {
        .system(size: size, weight: .medium, design: .default)
    }
}

/// Full-bleed ink-stone atmosphere (not a flat fill).
struct InkWashBackground: View {
    var accent: Color = .northStarCinnabar

    var body: some View {
        ZStack {
            Color.northStarVoid.ignoresSafeArea()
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
            RadialGradient(
                colors: [accent.opacity(0.16), .clear],
                center: UnitPoint(x: 0.85, y: 0.08),
                startRadius: 10,
                endRadius: 380
            )
            .ignoresSafeArea()
            RadialGradient(
                colors: [Color.northStarGold.opacity(0.06), .clear],
                center: UnitPoint(x: 0.1, y: 0.75),
                startRadius: 4,
                endRadius: 280
            )
            .ignoresSafeArea()
        }
    }
}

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
