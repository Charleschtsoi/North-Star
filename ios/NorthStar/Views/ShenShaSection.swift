import SwiftUI

/// Sparse allowlisted 神煞 chips — tap for reframe glossary (NS-12a).
struct ShenShaSection: View {
    let hits: [ShenShaHit]
    @EnvironmentObject private var environment: AppEnvironment
    @State private var selected: ShenShaHit?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("神煞小注")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(2)
            Text(ShenShaGlossary.educationLine)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarParchment.opacity(0.5))
                .fixedSize(horizontal: false, vertical: true)

            if hits.isEmpty {
                Text("此盤暫時沒有清單內的神煞標籤。這很常見。")
                    .font(NorthStarType.body(14))
                    .foregroundStyle(Color.northStarParchment.opacity(0.65))
            } else {
                chipRows
            }
        }
        .sheet(item: $selected) { hit in
            NavigationStack {
                ShenShaDetailSheet(hit: hit)
                    .environmentObject(environment)
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    private var chipRows: some View {
        let rows: [[ShenShaHit]] = stride(from: 0, to: hits.count, by: 3).map { start in
            Array(hits[start..<min(start + 3, hits.count)])
        }
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 8) {
                    ForEach(row) { hit in
                        Button {
                            selected = hit
                        } label: {
                            Text(hit.kind.rawValue)
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(Color.northStarParchment.opacity(0.9))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .overlay(
                                    Rectangle()
                                        .stroke(Color.northStarGold.opacity(0.35), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

private struct ShenShaDetailSheet: View {
    let hit: ShenShaHit

    private var entry: ShenShaGlossaryEntry {
        ShenShaGlossary.entry(for: hit.kind)
    }

    var body: some View {
        ZStack {
            Color.northStarVoid.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(hit.kind.rawValue)
                        .font(NorthStarType.display(28, weight: .medium))
                        .foregroundStyle(Color.northStarParchment)
                    Text("見於\(hit.pillars.joined(separator: "、"))柱 · 錨點 \(hit.anchor)")
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("傾向")
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(Color.northStarGold)
                            .tracking(2)
                        Text(entry.tendency)
                            .font(NorthStarType.body(16))
                            .foregroundStyle(Color.northStarParchment.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("可練習的節奏")
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(Color.northStarGold)
                            .tracking(2)
                        Text(entry.practice)
                            .font(NorthStarType.body(16))
                            .foregroundStyle(Color.northStarParchment.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Text(ShenShaGlossary.policyDisclaimer)
                        .font(NorthStarType.caption(11))
                        .foregroundStyle(Color.northStarParchment.opacity(0.4))
                        .lineSpacing(3)

                    // NS-47 / NS-69: 神煞 sheet → Explore learn handoff
                    GlossaryLearnMoreLink(
                        term: hit.kind.rawValue,
                        systemHint: "bazi",
                        label: ChartExploreCatalog.learnCTAZh
                    )
                }
                .padding(24)
            }
        }
        .preferredColorScheme(.dark)
    }
}
