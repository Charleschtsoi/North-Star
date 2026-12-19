import SwiftUI

/// Daily 「難日天氣」 composition — useful friction, never cruelty (NS-144).
///
/// Layout contract:
/// - Calm weather framing label
/// - One concrete lead sentence
/// - One 「可選」 gentle move chip
/// - Optional 「何以如此」 (NS-102) — never medical/financial guarantees
/// - Free tier fully readable (NS-116) — no SoftPaywall mid-ritual
///
/// Lives **below** the NS-99 skim fold, above weather meters. Soft days omit
/// this view entirely.
struct HardDayCompositionView: View {
    let composition: HardDaySignal.Composition
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    /// Optional NS-102 provenance hop (finite; never auto-expands).
    var onOpenProvenance: (() -> Void)? = nil
    let onShown: () -> Void
    let onOptionalMoveTapped: () -> Void

    @State private var shownFired = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(copy.weatherLabel)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.85))
                .tracking(1.6)
                .accessibilityIdentifier("hardDay.weatherLabel")
                .accessibilityAddTraits(.isHeader)

            Text(composition.leadZh)
                .font(NorthStarType.body(17))
                .foregroundStyle(Color.northStarParchment.opacity(0.92))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("hardDay.lead")

            Button {
                onOptionalMoveTapped()
            } label: {
                HStack(alignment: .top, spacing: 10) {
                    Text(copy.optionalChip)
                        .font(NorthStarType.caption(11))
                        .foregroundStyle(Color.northStarGold.opacity(0.9))
                        .tracking(1.2)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .overlay(
                            Rectangle()
                                .stroke(Color.northStarGold.opacity(0.35), lineWidth: 1)
                        )
                    Text(composition.optionalMoveZh)
                        .font(NorthStarType.body(15))
                        .foregroundStyle(Color.northStarParchment.opacity(0.88))
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("hardDay.optionalMove")
            .accessibilityLabel("\(copy.optionalChip) · \(composition.optionalMoveZh)")

            Text(copy.mutedNote)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.42))
                .accessibilityIdentifier("hardDay.mutedNote")

            // Free tier: hard-day path fully readable — never a blur / SoftPaywall teaser.
            Text(copy.freeNote)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.4))
                .accessibilityIdentifier("hardDay.freeReadable")
                .accessibilityHidden(true)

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
                .accessibilityIdentifier("hardDay.provenanceHop")
                .accessibilityLabel(HardDaySignal.SoftCopy.provenanceHopEn)
            }
        }
        .padding(.vertical, 4)
        // Ink/gold only — never cinnabar red-alert chrome.
        .accessibilityIdentifier("hardDay.surface")
        .onAppear {
            guard !shownFired else { return }
            shownFired = true
            onShown()
        }
        .transaction { txn in
            if reduceMotion { txn.animation = nil }
        }
    }

    private var copy: Copy {
        Copy(language: language)
    }

    private struct Copy {
        let language: AppPreferencesStore.Language

        var weatherLabel: String {
            language == .en
                ? HardDaySignal.SoftCopy.weatherLabelEn
                : HardDaySignal.SoftCopy.weatherLabelZh
        }

        var optionalChip: String {
            language == .en
                ? HardDaySignal.SoftCopy.optionalChipEn
                : HardDaySignal.SoftCopy.optionalChipZh
        }

        var mutedNote: String {
            language == .en
                ? HardDaySignal.SoftCopy.mutedNoteEn
                : HardDaySignal.SoftCopy.mutedNoteZh
        }

        var freeNote: String {
            language == .en
                ? HardDaySignal.SoftCopy.freeReadableEn
                : HardDaySignal.SoftCopy.freeReadableZh
        }

        var provenanceHop: String {
            language == .en
                ? HardDaySignal.SoftCopy.provenanceHopEn
                : HardDaySignal.SoftCopy.provenanceHopZh
        }
    }
}
