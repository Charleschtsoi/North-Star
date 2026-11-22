import SwiftUI

/// Calm 「兩種天氣」 dual-lens note for soft 八字×紫微 divergence (NS-117).
///
/// Lives **below** the NS-99 skim fold (after dual peek / lead). Never paints
/// empty chrome when resolved content is nil. Free tier keeps both lenses
/// readable — never blurred as a fear / FOMO teaser. No SoftPaywall gate.
struct DailySoftDivergenceView: View {
    let content: DailySoftDivergence.Content
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    /// Optional one-hop to 命盤 (never required to read divergence).
    var onOpenChart: (() -> Void)? = nil
    /// Optional one-hop to NS-102 「何以如此」 (finite; no compare tree).
    var onOpenProvenance: (() -> Void)? = nil
    let onShown: () -> Void
    let onBaziFocus: () -> Void
    let onZiweiFocus: () -> Void
    let onChartHandoff: () -> Void

    @State private var shownFired = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(copy.label)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.95))
                .tracking(1.4)
                .accessibilityIdentifier("dailyDivergence.label")

            lensBlock(
                systemLabel: copy.baziLabel,
                text: content.baziLens,
                identifier: "dailyDivergence.baziLens",
                onFocus: onBaziFocus
            )

            lensBlock(
                systemLabel: copy.ziweiLabel,
                text: content.ziweiLens,
                identifier: "dailyDivergence.ziweiLens",
                onFocus: onZiweiFocus
            )

            Text(content.bridge)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("dailyDivergence.bridge")

            // Free tier: disagreement stays readable — never a blur / SoftPaywall teaser.
            Text(copy.freeNote)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .accessibilityIdentifier("dailyDivergence.freeReadable")
                .accessibilityHidden(true)

            if onOpenChart != nil || onOpenProvenance != nil {
                HStack(spacing: 16) {
                    if onOpenProvenance != nil {
                        Button {
                            onOpenProvenance?()
                        } label: {
                            Text(copy.provenanceHop)
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                                .underline()
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("dailyDivergence.provenanceHop")
                        .accessibilityLabel(DailySoftDivergence.SoftCopy.provenanceHopEn)
                    }
                    if onOpenChart != nil {
                        Button {
                            onChartHandoff()
                            onOpenChart?()
                        } label: {
                            Text(copy.chartHop)
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                                .underline()
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("dailyDivergence.chartHop")
                        .accessibilityLabel(DailySoftDivergence.SoftCopy.chartHopEn)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityIdentifier("dailyDivergence.surface")
        .onAppear {
            guard !shownFired else { return }
            shownFired = true
            onShown()
        }
        .transaction { txn in
            if reduceMotion { txn.animation = nil }
        }
    }

    private func lensBlock(
        systemLabel: String,
        text: String,
        identifier: String,
        onFocus: @escaping () -> Void
    ) -> some View {
        Button {
            onFocus()
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(systemLabel)
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarGold.opacity(0.7))
                    .tracking(1.5)
                Text(text)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.88))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    // Never blur free-tier divergence.
                    .blur(radius: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private var copy: Copy {
        Copy.resolve(language: language)
    }

    private struct Copy {
        let label: String
        let baziLabel: String
        let ziweiLabel: String
        let freeNote: String
        let chartHop: String
        let provenanceHop: String

        static func resolve(language: AppPreferencesStore.Language) -> Copy {
            switch language {
            case .en:
                return Copy(
                    label: DailySoftDivergence.SoftCopy.labelEn,
                    baziLabel: DailySoftDivergence.SoftCopy.baziLabelEn,
                    ziweiLabel: DailySoftDivergence.SoftCopy.ziweiLabelEn,
                    freeNote: DailySoftDivergence.SoftCopy.freeReadableNoteEn,
                    chartHop: DailySoftDivergence.SoftCopy.chartHopEn,
                    provenanceHop: DailySoftDivergence.SoftCopy.provenanceHopEn
                )
            case .zhHant:
                return Copy(
                    label: DailySoftDivergence.SoftCopy.labelZh,
                    baziLabel: DailySoftDivergence.SoftCopy.baziLabelZh,
                    ziweiLabel: DailySoftDivergence.SoftCopy.ziweiLabelZh,
                    freeNote: DailySoftDivergence.SoftCopy.freeReadableNoteZh,
                    chartHop: DailySoftDivergence.SoftCopy.chartHopZh,
                    provenanceHop: DailySoftDivergence.SoftCopy.provenanceHopZh
                )
            }
        }
    }
}
