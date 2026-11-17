import SwiftUI

/// One-breath 「今日可做」 chip before 「今日已讀」 (NS-112).
///
/// At most one soft agency line + 「略過」. Selection is acknowledgment only —
/// no timer, checklist streak, XP, or later guilt ping.
struct MorningMicroIntentView: View {
    let candidate: MorningMicroIntentCandidate
    let outcome: MorningMicroIntentOutcome
    let language: AppPreferencesStore.Language
    let onChoose: () -> Void
    let onSkip: () -> Void
    let onShown: () -> Void

    @State private var shownFired = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(copy.title)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .tracking(2.0)
                .accessibilityIdentifier("morningMicroIntent.title")

            Button(action: onChoose) {
                Text(candidate.display(language: language))
                    .font(NorthStarType.body(15))
                    .foregroundStyle(
                        outcome == .chosen
                            ? Color.northStarParchment
                            : Color.northStarParchment.opacity(0.9)
                    )
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(
                                outcome == .chosen
                                    ? Color.northStarGold.opacity(0.14)
                                    : Color.northStarParchment.opacity(0.06)
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(
                                Color.northStarGold.opacity(outcome == .chosen ? 0.45 : 0.22),
                                lineWidth: 1
                            )
                    )
            }
            .buttonStyle(.plain)
            .disabled(outcome != .pending)
            .accessibilityIdentifier("morningMicroIntent.choose")
            .accessibilityLabel(candidate.displayEn)
            .accessibilityHint("Optional soft action for today; skip anytime")

            if outcome == .pending {
                Button(action: onSkip) {
                    Text(copy.skip)
                        .font(NorthStarType.caption(13))
                        .foregroundStyle(Color.northStarGold.opacity(0.75))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("morningMicroIntent.skip")
                .accessibilityLabel(MorningMicroIntentCopy.skipEn)
            }
        }
        .padding(.top, 4)
        .accessibilityIdentifier("morningMicroIntent.surface")
        .onAppear {
            guard !shownFired else { return }
            shownFired = true
            onShown()
        }
    }

    private var copy: MorningMicroIntentCopy.Resolved {
        MorningMicroIntentCopy.resolve(language: language)
    }
}
