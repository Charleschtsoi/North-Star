import SwiftUI

/// 合盤 「相處節奏」 dual weather rows — not a casino fate ring (NS-105).
///
/// Composition: weather rows → agency headline + factor bullets → optional 「細節」
/// (demoted numerics). Free MVP always shows both 八字 / 紫微 rows.
struct HepanRhythmScoreView: View {
    let presentation: HepanRhythmPresentation
    let language: AppPreferencesStore.Language
    let onView: () -> Void
    let onDetailExpand: () -> Void
    /// NS-147 — when true, mute low-band meter chrome (never cinnabar / fate %).
    var isFriction: Bool = false

    @State private var detailExpanded = false
    @State private var didTrackView = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(sectionTitle)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.85))
                .tracking(2)
                .accessibilityIdentifier("hepan.rhythm.sectionTitle")

            VStack(spacing: 10) {
                ForEach(presentation.meters) { meter in
                    meterRow(meter)
                }
            }
            .accessibilityIdentifier("hepan.rhythm.meters")
            .opacity(isFriction ? 0.9 : 1.0)

            Text(presentation.headline(language: language))
                .font(NorthStarType.display(20))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("hepan.lens.headline")

            VStack(alignment: .leading, spacing: 6) {
                ForEach(
                    Array(presentation.factorLines(language: language).enumerated()),
                    id: \.offset
                ) { _, line in
                    Text(line)
                        .font(NorthStarType.body(14))
                        .foregroundStyle(Color.northStarParchment.opacity(0.8))
                }
            }
            .accessibilityIdentifier("hepan.rhythm.factors")

            detailDisclosure

            if presentation.showsFullDual {
                Text(
                    language == .en
                        ? HepanRhythmScoreCopyBank.freeFullNoteEn
                        : HepanRhythmScoreCopyBank.freeFullNoteZh
                )
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.55))
                .accessibilityIdentifier("hepan.rhythm.freeFullNote")
            }
        }
        .padding(.top, 8)
        .accessibilityIdentifier("hepan.rhythm.detail")
        // Keep NS-91 identifier so existing smoke tests still find the detail block.
        .accessibilityElement(children: .contain)
        .background(Color.clear)
        .onAppear {
            guard !didTrackView else { return }
            didTrackView = true
            onView()
        }
    }

    private var sectionTitle: String {
        language == .en
            ? HepanRhythmScoreCopyBank.sectionTitleEn
            : HepanRhythmScoreCopyBank.sectionTitleZh
    }

    @ViewBuilder
    private func meterRow(_ meter: HepanRhythmMeter) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(meter.title(language: language))
                    .font(NorthStarType.body(15, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)

                Spacer(minLength: 0)

                Text(meter.band.label(language: language))
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(
                        Color.northStarParchment.opacity(
                            0.72 * HepanFrictionSignal.meterOpacity(
                                for: meter.band,
                                isFriction: isFriction
                            )
                        )
                    )
            }

            // Quiet ink track + gold fill — never cinnabar "danger" / fate ring.
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.northStarParchment.opacity(0.08))
                    Capsule()
                        .fill(
                            Color.northStarGold.opacity(
                                0.42 * HepanFrictionSignal.meterOpacity(
                                    for: meter.band,
                                    isFriction: isFriction
                                )
                            )
                        )
                        .frame(width: max(8, geo.size.width * meter.band.barFill))
                }
            }
            .frame(height: 4)
            .accessibilityHidden(true)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(
            HepanFrictionSignal.meterOpacity(for: meter.band, isFriction: isFriction)
        )
        .overlay(
            Rectangle()
                .stroke(Color.northStarParchment.opacity(0.08), lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            language == .en ? meter.accessibilityLabelEn : meter.accessibilityLabelZh
        )
        .accessibilityIdentifier("hepan.rhythm.meter.\(meter.id)")
    }

    private var detailDisclosure: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                let willExpand = !detailExpanded
                detailExpanded.toggle()
                if willExpand {
                    onDetailExpand()
                }
            } label: {
                HStack(spacing: 6) {
                    Text(
                        language == .en
                            ? HepanRhythmScoreCopyBank.detailControlEn
                            : HepanRhythmScoreCopyBank.detailControlZh
                    )
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    Image(systemName: detailExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Color.northStarGold.opacity(0.8))
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("hepan.rhythm.detailToggle")

            if detailExpanded {
                VStack(alignment: .leading, spacing: 4) {
                    Text(detailOverallLine)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.85))
                    Text(detailLensLine)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.7))
                    Text(detailDualLine)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarParchment.opacity(0.55))
                }
                .accessibilityIdentifier("hepan.lens.score")
            }
        }
    }

    private var detailOverallLine: String {
        let label = language == .en
            ? HepanRhythmScoreCopyBank.detailOverallEn
            : HepanRhythmScoreCopyBank.detailOverallZh
        return "\(label)：\(presentation.overallScore)"
    }

    private var detailLensLine: String {
        let label = language == .en
            ? HepanRhythmScoreCopyBank.detailLensEn
            : HepanRhythmScoreCopyBank.detailLensZh
        return "\(presentation.lens.label(language: language)) · \(label) \(presentation.lensScore)"
    }

    private var detailDualLine: String {
        guard presentation.meters.count >= 2 else { return "" }
        let bazi = presentation.meters[0].score
        let ziwei = presentation.meters[1].score
        return language == .en
            ? "BaZi \(bazi) · Zi Wei \(ziwei) — reference only"
            : "八字 \(bazi) · 紫微 \(ziwei) — 僅供參考"
    }
}
