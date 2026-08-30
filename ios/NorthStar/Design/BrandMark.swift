import SwiftUI

/// In-app 北辰 mark — gold Polaris + cinnabar ring on void (matches AppIcon).
struct BrandMark: View {
    var size: CGFloat = 88

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.northStarCinnabar.opacity(0.9), lineWidth: max(1.5, size * 0.028))
                .frame(width: size * 0.78, height: size * 0.78)
            PolarStar()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.northStarGold.opacity(0.95),
                            Color.northStarGold,
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: size * 0.28
                    )
                )
                .frame(width: size * 0.38, height: size * 0.52)
                .shadow(color: Color.northStarGold.opacity(0.35), radius: size * 0.08)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Four-point star, slightly taller than wide — celestial pivot, not a compass needle.
struct PolarStar: Shape {
    func path(in rect: CGRect) -> Path {
        let cx = rect.midX
        let cy = rect.midY
        let waist = min(rect.width, rect.height) * 0.11
        var path = Path()
        path.move(to: CGPoint(x: cx, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: cy),
            control: CGPoint(x: cx + waist, y: cy - waist)
        )
        path.addQuadCurve(
            to: CGPoint(x: cx, y: rect.maxY),
            control: CGPoint(x: cx + waist, y: cy + waist)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: cy),
            control: CGPoint(x: cx - waist, y: cy + waist)
        )
        path.addQuadCurve(
            to: CGPoint(x: cx, y: rect.minY),
            control: CGPoint(x: cx - waist, y: cy - waist)
        )
        path.closeSubpath()
        return path
    }
}

#Preview {
    ZStack {
        Color.northStarVoid.ignoresSafeArea()
        BrandMark(size: 160)
    }
}
