import SwiftUI

/// Home hero CTA for the one-tap morning life-guidance ritual (NS-60).
///
/// Shows 「今日指引」 with a 日主 · 命宮主星 chip and calm loading / empty / error
/// states. Tapping deep-links to NS-32 Daily via `AppNavigationStore`.
///
/// NS-126 — when an optional cue is set, paints one soft 「接在…之後」 line
/// (no empty placeholder when unset). Cue never schedules pushes.
struct MorningRitualCTA: View {
    let model: MorningRitualModel
    /// Optional NS-126 cue line; `nil` keeps Home chrome identical to pre-cue.
    var cueLine: String? = nil
    let onOpenDaily: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(model.copy.primaryTitle)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .tracking(3)
                .accessibilityIdentifier("morningRitual.title")
                .accessibilityLabel(model.copy.titleEn)

            if let cueLine, !cueLine.isEmpty {
                Text(cueLine)
                    .font(NorthStarType.body(14, weight: .medium))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                    .accessibilityIdentifier("morningRitual.cueLine")
                    .accessibilityLabel(cueLine)
            }

            if let chip = model.identityChip, !chip.isEmpty {
                Text(chip)
                    .font(NorthStarType.display(22, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("morningRitual.identityChip")
                    .accessibilityLabel(chip)
            }

            Text(model.copy.primarySupporting)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("morningRitual.supporting")
                .accessibilityLabel(model.copy.supportingEn)

            Button(action: handleTap) {
                HStack {
                    if model.phase == .loading {
                        ProgressView()
                            .tint(Color.northStarParchment)
                    }
                    Text(model.copy.primaryCTA)
                }
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .disabled(!model.canOpenDaily)
            .accessibilityIdentifier("morningRitual.cta")
            .accessibilityLabel(model.copy.ctaEn)
            .accessibilityHint("Opens today's daily fortune")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
        .accessibilityIdentifier("morningRitual.card")
        .accessibilityElement(children: .contain)
    }

    private func handleTap() {
        guard model.canOpenDaily else { return }
        onOpenDaily()
    }
}
