import SwiftUI

/// 合盤 「難處天氣」 composition — useful friction, never doom (NS-147).
///
/// Layout contract:
/// - Calm weather framing label (parallel to NS-105 / NS-144)
/// - One concrete lead sentence
/// - One 「可選」 care move chip
/// - Optional 「何以如此」 (NS-133) — never medical/relationship guarantees
/// - Free tier fully readable — no SoftPaywall mid-ritual
/// - Never shows birth details or the other person’s 忌 as sharebait
///
/// Soft/ease pairs omit this view entirely. Lives above muted rhythm meters.
struct HepanFrictionCompositionView: View {
    let composition: HepanFrictionSignal.Composition
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    /// Optional NS-133 provenance hop (finite; never auto-expands).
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
                .accessibilityIdentifier("hepanFriction.weatherLabel")
                .accessibilityAddTraits(.isHeader)

            Text(composition.leadZh)
                .font(NorthStarType.body(17))
                .foregroundStyle(Color.northStarParchment.opacity(0.92))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("hepanFriction.lead")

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
            .accessibilityIdentifier("hepanFriction.optionalMove")
            .accessibilityLabel("\(copy.optionalChip) · \(composition.optionalMoveZh)")

            Text(copy.mutedNote)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.42))
                .accessibilityIdentifier("hepanFriction.mutedNote")

            // Free tier: friction path fully readable — never a blur / SoftPaywall teaser.
            Text(copy.freeNote)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.4))
                .accessibilityIdentifier("hepanFriction.freeReadable")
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
                .accessibilityIdentifier("hepanFriction.provenanceHop")
                .accessibilityLabel(HepanFrictionSignal.SoftCopy.provenanceHopEn)
            }
        }
        .padding(.vertical, 4)
        // Ink/gold only — never cinnabar red-alert / fate-% chrome.
        .accessibilityIdentifier("hepanFriction.surface")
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
                ? HepanFrictionSignal.SoftCopy.weatherLabelEn
                : HepanFrictionSignal.SoftCopy.weatherLabelZh
        }

        var optionalChip: String {
            language == .en
                ? HepanFrictionSignal.SoftCopy.optionalChipEn
                : HepanFrictionSignal.SoftCopy.optionalChipZh
        }

        var mutedNote: String {
            language == .en
                ? HepanFrictionSignal.SoftCopy.mutedNoteEn
                : HepanFrictionSignal.SoftCopy.mutedNoteZh
        }

        var freeNote: String {
            language == .en
                ? HepanFrictionSignal.SoftCopy.freeReadableEn
                : HepanFrictionSignal.SoftCopy.freeReadableZh
        }

        var provenanceHop: String {
            language == .en
                ? HepanFrictionSignal.SoftCopy.provenanceHopEn
                : HepanFrictionSignal.SoftCopy.provenanceHopZh
        }
    }
}
