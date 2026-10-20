import SwiftUI

/// Soft ink-fade morning complete footer (NS-78).
///
/// Shown after 「今日已讀」 — finite closure, max one quiet secondary nudge.
struct MorningRitualCompleteFooter: View {
    let isComplete: Bool
    /// When true, user can tap explicit 「今日已讀」 (identity + insight already seen).
    let canMarkDone: Bool
    let language: AppPreferencesStore.Language
    /// Optional single secondary nudge after complete (nil = none).
    let secondaryNudgeTitle: String?
    let onExplicitDone: () -> Void
    let onSecondaryNudge: (() -> Void)?

    @State private var fadeIn = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if isComplete {
                doneBanner
                if let secondaryNudgeTitle, let onSecondaryNudge {
                    Button(action: onSecondaryNudge) {
                        Text(secondaryNudgeTitle)
                            .font(NorthStarType.caption(13))
                            .foregroundStyle(Color.northStarGold.opacity(0.7))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("morningRitual.secondaryNudge")
                }
            } else {
                Button(action: onExplicitDone) {
                    Text(
                        language == .en
                            ? MorningRitualCompleteCopy.explicitCTAEn
                            : MorningRitualCompleteCopy.explicitCTAZh
                    )
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .disabled(!canMarkDone)
                .opacity(canMarkDone ? 1 : 0.45)
                .accessibilityIdentifier("morningRitual.explicitDone")
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.55)) {
                fadeIn = true
            }
        }
    }

    private var doneBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(
                language == .en
                    ? MorningRitualCompleteCopy.doneEn
                    : MorningRitualCompleteCopy.doneZh
            )
            .font(NorthStarType.body(17))
            .foregroundStyle(Color.northStarParchment.opacity(0.92))
            .lineSpacing(5)
            .accessibilityIdentifier("morningRitual.doneBanner")

            if language != .en {
                Text(MorningRitualCompleteCopy.doneEn)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarParchment.opacity(0.45))
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(fadeIn ? 1 : 0)
        .accessibilityIdentifier("morningRitual.completeFooter")
    }
}
