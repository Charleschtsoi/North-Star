import SwiftUI

/// Motion primitives for 水墨 UI (Product Spec §4.1 / NS-41).
///
/// ink dissolve · 太極 spinner · pillar flip · star shimmer.
enum InkMotion {
    /// Named primitive identifiers (tests + analytics).
    static let primitiveNames = [
        "inkDissolve",
        "taijiSpinner",
        "pillarFlip",
        "starShimmer",
    ]

    static let inkDissolveDuration: Double = 0.55
    static let taijiPeriod: Double = 1.6
    static let pillarFlipDuration: Double = 0.45
    static let starShimmerPeriod: Double = 2.4
}

/// Ink-wash dissolve transition — opacity + slight vertical bleed.
struct InkDissolveModifier: ViewModifier {
    var isVisible: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isVisible ? 1 : 0)
            .offset(y: isVisible ? 0 : 8)
            .blur(radius: isVisible ? 0 : 4)
            .animation(.easeInOut(duration: InkMotion.inkDissolveDuration), value: isVisible)
            .accessibilityIdentifier("motion.inkDissolve")
    }
}

extension View {
    func inkDissolve(visible: Bool) -> some View {
        modifier(InkDissolveModifier(isVisible: visible))
    }
}

/// 太極 rotation loading spinner — yin/yang disk on TimelineView.
struct TaijiSpinnerView: View {
    var size: CGFloat = 44

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let angle = Angle.degrees((t.truncatingRemainder(dividingBy: InkMotion.taijiPeriod) / InkMotion.taijiPeriod) * 360)
            TaijiDisk()
                .fill(Color.northStarParchment.opacity(0.9))
                .overlay(
                    TaijiDisk()
                        .stroke(Color.northStarGold.opacity(0.45), lineWidth: 1)
                )
                .frame(width: size, height: size)
                .rotationEffect(angle)
        }
        .accessibilityLabel("載入中")
        .accessibilityIdentifier("motion.taijiSpinner")
    }
}

/// Minimal yin-yang disk (line-art 水墨).
struct TaijiDisk: Shape {
    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        let c = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        path.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        // S-curve divider
        path.move(to: CGPoint(x: c.x, y: c.y - r))
        path.addCurve(
            to: CGPoint(x: c.x, y: c.y + r),
            control1: CGPoint(x: c.x + r * 0.55, y: c.y - r * 0.35),
            control2: CGPoint(x: c.x - r * 0.55, y: c.y + r * 0.35)
        )
        let eyeR = r * 0.12
        path.addEllipse(in: CGRect(x: c.x - eyeR, y: c.y - r * 0.45 - eyeR, width: eyeR * 2, height: eyeR * 2))
        path.addEllipse(in: CGRect(x: c.x - eyeR, y: c.y + r * 0.45 - eyeR, width: eyeR * 2, height: eyeR * 2))
        return path
    }
}

/// 八字 pillar flip — 3D-ish Y rotation for 天干地支 reveal.
struct PillarFlipModifier: ViewModifier {
    var flipped: Bool

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(
                .degrees(flipped ? 180 : 0),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.55
            )
            .animation(.easeInOut(duration: InkMotion.pillarFlipDuration), value: flipped)
            .accessibilityIdentifier("motion.pillarFlip")
    }
}

extension View {
    func pillarFlip(_ flipped: Bool) -> some View {
        modifier(PillarFlipModifier(flipped: flipped))
    }
}

/// Star shimmer — soft opacity pulse for 紫微 廟/旺 stars (TimelineView).
struct StarShimmerModifier: ViewModifier {
    var active: Bool

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !active)) { context in
            let phase: Double
            if active {
                let t = context.date.timeIntervalSinceReferenceDate
                phase = (sin((t / InkMotion.starShimmerPeriod) * 2 * .pi) + 1) / 2
            } else {
                phase = 0.5
            }
            content
                .opacity(0.72 + 0.28 * phase)
                .shadow(
                    color: Color.northStarGold.opacity(active ? 0.18 + 0.22 * phase : 0),
                    radius: active ? 3 + 2 * phase : 0
                )
        }
        .accessibilityIdentifier("motion.starShimmer")
    }
}

extension View {
    func starShimmer(active: Bool = true) -> some View {
        modifier(StarShimmerModifier(active: active))
    }
}
