import SwiftUI

/// Post-Pause 「暫停結束」 agency-affirming resume sheet (NS-124).
///
/// One-shot after Pause ends: identity + warm affirmation + primary CTA → Daily.
/// No catch-up bullets, no missed-day red chrome, no paywall.
struct PauseResumeSheet: View {
    let content: PauseResumeContent
    let language: AppPreferencesStore.Language
    let onContinue: () -> Void
    let onDismissLater: () -> Void

    var body: some View {
        ZStack {
            InkWashBackground()
            VStack(alignment: .leading, spacing: 0) {
                Text(PauseResumeCopy.string(PauseResumeCopy.Keys.title, language: language))
                    .font(NorthStarType.display(28, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("pauseResume.title")

                Text(content.identityLine)
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarGold.opacity(0.95))
                    .tracking(1.2)
                    .padding(.top, 12)
                    .accessibilityIdentifier("pauseResume.identity")

                Text(content.welcome)
                    .font(NorthStarType.body(16))
                    .foregroundStyle(Color.northStarParchment.opacity(0.88))
                    .lineSpacing(5)
                    .padding(.top, 20)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("pauseResume.welcome")

                Text(content.todaySummary)
                    .font(NorthStarType.display(20, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .padding(.top, 28)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("pauseResume.todaySummary")

                Spacer(minLength: 24)

                Button(action: onContinue) {
                    Text(PauseResumeCopy.string(PauseResumeCopy.Keys.primaryCTA, language: language))
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .accessibilityIdentifier("pauseResume.primaryCTA")
                .accessibilityLabel(
                    PauseResumeCopy.string(PauseResumeCopy.Keys.primaryCTA, language: .en)
                )

                Button(action: onDismissLater) {
                    Text(PauseResumeCopy.string(PauseResumeCopy.Keys.secondaryCTA, language: language))
                        .font(NorthStarType.body(14))
                        .foregroundStyle(Color.northStarParchment.opacity(0.72))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 16)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("pauseResume.secondaryCTA")
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        // Explicitly no cinnabar / red missed-day chrome on this surface.
        .accessibilityIdentifier("pauseResume.sheet")
    }
}
