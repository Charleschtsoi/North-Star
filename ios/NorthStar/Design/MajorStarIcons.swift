import SwiftUI

/// Line-art 水墨 glyphs for the 十四主星 (Product Spec §4.1 / NS-41).
///
/// Each major star gets a unique minimal `Shape` — not SF Symbols — so 紫微盤
/// iconography stays brand-consistent and distinguishable at small sizes.
enum MajorStarIcons {
    /// Canonical 14 majors (紫微系 6 + 天府系 8), matching `StarBrightness.majorStarsZh`.
    static let allZh: [String] = [
        "紫微", "天機", "太陽", "武曲", "天同", "廉貞",
        "天府", "太陰", "貪狼", "巨門", "天相", "天梁", "七殺", "破軍",
    ]

    /// Unique glyph key per star (for tests + asset mapping).
    static let glyphKeys: [String: String] = [
        "紫微": "polarCrown",
        "天機": "gearOrbit",
        "太陽": "solarDisk",
        "武曲": "bladeArc",
        "天同": "twinDots",
        "廉貞": "diamondCore",
        "天府": "treasuryVault",
        "太陰": "crescentMoon",
        "貪狼": "wolfFang",
        "巨門": "gatePillars",
        "天相": "ministerSeal",
        "天梁": "bridgeBeam",
        "七殺": "spearPoint",
        "破軍": "shatterBurst",
    ]

    static func glyphKey(for nameZh: String) -> String? {
        glyphKeys[nameZh]
    }

    static func hasUniqueGlyph(_ nameZh: String) -> Bool {
        glyphKeys[nameZh] != nil
    }

    /// All glyph keys are unique across the 14 majors.
    static var allGlyphKeysUnique: Bool {
        let values = Array(glyphKeys.values)
        return Set(values).count == values.count && values.count == 14
    }
}

/// Renders the line-art glyph for a 主星.
struct MajorStarIconView: View {
    let nameZh: String
    var size: CGFloat = 18
    var tint: Color = .northStarParchment

    var body: some View {
        MajorStarGlyph(nameZh: nameZh)
            .stroke(tint, style: StrokeStyle(lineWidth: max(1, size * 0.07), lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .accessibilityLabel(nameZh)
            .accessibilityIdentifier("icon.majorStar.\(nameZh)")
    }
}

/// Dispatches to the unique glyph `Shape` for a 主星 name.
struct MajorStarGlyph: Shape {
    let nameZh: String

    func path(in rect: CGRect) -> Path {
        switch MajorStarIcons.glyphKey(for: nameZh) {
        case "polarCrown": return PolarCrownGlyph().path(in: rect)
        case "gearOrbit": return GearOrbitGlyph().path(in: rect)
        case "solarDisk": return SolarDiskGlyph().path(in: rect)
        case "bladeArc": return BladeArcGlyph().path(in: rect)
        case "twinDots": return TwinDotsGlyph().path(in: rect)
        case "diamondCore": return DiamondCoreGlyph().path(in: rect)
        case "treasuryVault": return TreasuryVaultGlyph().path(in: rect)
        case "crescentMoon": return CrescentMoonGlyph().path(in: rect)
        case "wolfFang": return WolfFangGlyph().path(in: rect)
        case "gatePillars": return GatePillarsGlyph().path(in: rect)
        case "ministerSeal": return MinisterSealGlyph().path(in: rect)
        case "bridgeBeam": return BridgeBeamGlyph().path(in: rect)
        case "spearPoint": return SpearPointGlyph().path(in: rect)
        case "shatterBurst": return ShatterBurstGlyph().path(in: rect)
        default: return Circle().path(in: rect)
        }
    }
}

// MARK: - Glyph shapes (unique per 主星)

struct PolarCrownGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let mid = rect.midX
        p.move(to: CGPoint(x: rect.minX + rect.width * 0.15, y: rect.maxY * 0.75))
        p.addLine(to: CGPoint(x: mid, y: rect.minY + rect.height * 0.12))
        p.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.15, y: rect.maxY * 0.75))
        p.addLine(to: CGPoint(x: mid, y: rect.maxY * 0.55))
        p.closeSubpath()
        return p
    }
}

struct GearOrbitGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) * 0.32
        p.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        for i in 0..<6 {
            let a = Double(i) * .pi / 3
            let x = c.x + CGFloat(cos(a)) * r * 1.35
            let y = c.y + CGFloat(sin(a)) * r * 1.35
            p.addEllipse(in: CGRect(x: x - 1.5, y: y - 1.5, width: 3, height: 3))
        }
        return p
    }
}

struct SolarDiskGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) * 0.28
        p.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        for i in 0..<8 {
            let a = Double(i) * .pi / 4
            let inner = r * 1.2
            let outer = r * 1.55
            p.move(to: CGPoint(x: c.x + CGFloat(cos(a)) * inner, y: c.y + CGFloat(sin(a)) * inner))
            p.addLine(to: CGPoint(x: c.x + CGFloat(cos(a)) * outer, y: c.y + CGFloat(sin(a)) * outer))
        }
        return p
    }
}

struct BladeArcGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + rect.width * 0.2, y: rect.maxY * 0.8))
        p.addQuadCurve(
            to: CGPoint(x: rect.maxX * 0.85, y: rect.minY + rect.height * 0.2),
            control: CGPoint(x: rect.midX, y: rect.minY)
        )
        p.addLine(to: CGPoint(x: rect.maxX * 0.7, y: rect.minY + rect.height * 0.35))
        return p
    }
}

struct TwinDotsGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let r = min(rect.width, rect.height) * 0.16
        p.addEllipse(in: CGRect(x: rect.midX - r * 2.2, y: rect.midY - r, width: r * 2, height: r * 2))
        p.addEllipse(in: CGRect(x: rect.midX + r * 0.2, y: rect.midY - r, width: r * 2, height: r * 2))
        return p
    }
}

struct DiamondCoreGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.12))
        p.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.18, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.12))
        p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.18, y: rect.midY))
        p.closeSubpath()
        return p
    }
}

struct TreasuryVaultGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let inset = rect.width * 0.18
        p.addRoundedRect(
            in: CGRect(x: inset, y: rect.height * 0.28, width: rect.width - inset * 2, height: rect.height * 0.5),
            cornerSize: CGSize(width: 3, height: 3)
        )
        p.move(to: CGPoint(x: rect.midX, y: rect.height * 0.28))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.height * 0.78))
        return p
    }
}

struct CrescentMoonGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) * 0.36
        p.addArc(center: c, radius: r, startAngle: .degrees(-60), endAngle: .degrees(240), clockwise: false)
        p.addArc(center: CGPoint(x: c.x + r * 0.35, y: c.y), radius: r * 0.78, startAngle: .degrees(220), endAngle: .degrees(-40), clockwise: true)
        p.closeSubpath()
        return p
    }
}

struct WolfFangGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + rect.width * 0.25, y: rect.maxY * 0.75))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.15))
        p.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.25, y: rect.maxY * 0.75))
        return p
    }
}

struct GatePillarsGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width * 0.12
        p.addRect(CGRect(x: rect.minX + rect.width * 0.22, y: rect.minY + rect.height * 0.2, width: w, height: rect.height * 0.6))
        p.addRect(CGRect(x: rect.maxX - rect.width * 0.22 - w, y: rect.minY + rect.height * 0.2, width: w, height: rect.height * 0.6))
        p.move(to: CGPoint(x: rect.minX + rect.width * 0.22, y: rect.minY + rect.height * 0.28))
        p.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.22, y: rect.minY + rect.height * 0.28))
        return p
    }
}

struct MinisterSealGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let inset = rect.width * 0.2
        p.addRect(CGRect(x: inset, y: inset, width: rect.width - inset * 2, height: rect.height - inset * 2))
        p.move(to: CGPoint(x: rect.midX, y: inset + 2))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - inset - 2))
        p.move(to: CGPoint(x: inset + 2, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX - inset - 2, y: rect.midY))
        return p
    }
}

struct BridgeBeamGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + rect.width * 0.12, y: rect.maxY * 0.65))
        p.addQuadCurve(
            to: CGPoint(x: rect.maxX - rect.width * 0.12, y: rect.maxY * 0.65),
            control: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.15)
        )
        p.move(to: CGPoint(x: rect.minX + rect.width * 0.2, y: rect.maxY * 0.72))
        p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.2, y: rect.maxY * 0.85))
        p.move(to: CGPoint(x: rect.maxX - rect.width * 0.2, y: rect.maxY * 0.72))
        p.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.2, y: rect.maxY * 0.85))
        return p
    }
}

struct SpearPointGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.1))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY * 0.85))
        p.move(to: CGPoint(x: rect.midX - rect.width * 0.22, y: rect.minY + rect.height * 0.35))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.1))
        p.addLine(to: CGPoint(x: rect.midX + rect.width * 0.22, y: rect.minY + rect.height * 0.35))
        return p
    }
}

struct ShatterBurstGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        for i in 0..<5 {
            let a = Double(i) * (2 * .pi / 5) - .pi / 2
            p.move(to: c)
            p.addLine(to: CGPoint(
                x: c.x + CGFloat(cos(a)) * rect.width * 0.4,
                y: c.y + CGFloat(sin(a)) * rect.height * 0.4
            ))
        }
        return p
    }
}
