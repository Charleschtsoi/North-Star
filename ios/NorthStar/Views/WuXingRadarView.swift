import SwiftUI

/// Pentagonal 五行 strength radar (NS-28).
struct WuXingRadarView: View {
    /// Ratios keyed by 木/火/土/金/水 (0…1).
    let ratios: [String: Double]
    var size: CGFloat = 200

    private var values: [CGFloat] {
        WuXingColors.orderZh.map { CGFloat(ratios[$0] ?? 0) }
    }

    var body: some View {
        VStack(spacing: 14) {
            Text("五行氣象")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)
                .frame(maxWidth: .infinity, alignment: .leading)

            ZStack {
                Canvas { context, canvasSize in
                    let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                    let radius = min(canvasSize.width, canvasSize.height) * 0.38
                    drawGrid(context: context, center: center, radius: radius)
                    drawPolygon(context: context, center: center, radius: radius, values: values)
                }
                .frame(width: size, height: size)
                .accessibilityLabel(accessibilitySummary)

                ForEach(Array(WuXingColors.orderZh.enumerated()), id: \.offset) { idx, el in
                    label(el, at: idx)
                }
            }
            .frame(width: size + 36, height: size + 36)
            .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier("bazi.wuxingRadar")
    }

    private var accessibilitySummary: String {
        WuXingColors.orderZh.map { el in
            let pct = Int(((ratios[el] ?? 0) * 100).rounded())
            return "\(el)\(pct)"
        }.joined(separator: "、")
    }

    private func label(_ element: String, at index: Int) -> some View {
        let angle = angle(for: index)
        let r = size * 0.48
        let x = sin(angle) * r
        let y = -cos(angle) * r
        return Text(element)
            .font(NorthStarType.caption(12))
            .foregroundStyle(WuXingColors.color(forElementZh: element))
            .offset(x: x, y: y)
    }

    private func angle(for index: Int) -> CGFloat {
        CGFloat(index) / 5.0 * 2 * .pi
    }

    private func drawGrid(context: GraphicsContext, center: CGPoint, radius: CGFloat) {
        for ring in 1...3 {
            let r = radius * CGFloat(ring) / 3
            var path = Path()
            for i in 0..<5 {
                let a = angle(for: i)
                let p = CGPoint(x: center.x + sin(a) * r, y: center.y - cos(a) * r)
                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            path.closeSubpath()
            context.stroke(path, with: .color(Color.northStarGold.opacity(0.18)), lineWidth: 1)
        }
        for i in 0..<5 {
            let a = angle(for: i)
            var spoke = Path()
            spoke.move(to: center)
            spoke.addLine(to: CGPoint(x: center.x + sin(a) * radius, y: center.y - cos(a) * radius))
            context.stroke(spoke, with: .color(Color.northStarGold.opacity(0.12)), lineWidth: 1)
        }
    }

    private func drawPolygon(
        context: GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        values: [CGFloat]
    ) {
        var path = Path()
        for i in 0..<5 {
            let a = angle(for: i)
            let v = max(0.05, min(1, values[i]))
            let p = CGPoint(
                x: center.x + sin(a) * radius * v,
                y: center.y - cos(a) * radius * v
            )
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        context.fill(path, with: .color(Color.northStarCinnabar.opacity(0.22)))
        context.stroke(path, with: .color(Color.northStarCinnabar.opacity(0.85)), lineWidth: 1.5)
    }
}
