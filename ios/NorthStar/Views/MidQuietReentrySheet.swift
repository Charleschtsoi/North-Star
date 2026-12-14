import SwiftUI

/// Mid-quiet 「今天就好」 re-entry sheet after ~7–13 quiet days (NS-139).
///
/// Thin welcome: identity + one kind line + primary CTA → Daily.
/// No catch-up bullets, no missed-day red chrome, no paywall, no long-chapter framing.
struct MidQuietReentrySheet: View {
    let content: MidQuietReentryContent
    let language: AppPreferencesStore.Language
    let onContinue: () -> Void
    let onDismissLater: () -> Void

    var body: some View {
        ZStack {
            InkWashBackground()
            VStack(alignment: .leading, spacing: 0) {
                Text(MidQuietReentryCopy.string(MidQuietReentryCopy.Keys.title, language: language))
                    .font(NorthStarType.display(28, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("midQuietReentry.title")

                Text(content.identityLine)
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarGold.opacity(0.95))
                    .tracking(1.2)
                    .padding(.top, 12)
                    .accessibilityIdentifier("midQuietReentry.identity")

                Text(content.welcome)
                    .font(NorthStarType.body(16))
                    .foregroundStyle(Color.northStarParchment.opacity(0.88))
                    .lineSpacing(5)
                    .padding(.top, 20)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("midQuietReentry.welcome")

                Text(content.todaySummary)
                    .font(NorthStarType.display(20, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .padding(.top, 28)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("midQuietReentry.todaySummary")

                Spacer(minLength: 24)

                Button(action: onContinue) {
                    Text(MidQuietReentryCopy.string(MidQuietReentryCopy.Keys.primaryCTA, language: language))
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .accessibilityIdentifier("midQuietReentry.primaryCTA")
                .accessibilityLabel(
                    MidQuietReentryCopy.string(MidQuietReentryCopy.Keys.primaryCTA, language: .en)
                )

                Button(action: onDismissLater) {
                    Text(MidQuietReentryCopy.string(MidQuietReentryCopy.Keys.secondaryCTA, language: language))
                        .font(NorthStarType.body(14))
                        .foregroundStyle(Color.northStarParchment.opacity(0.72))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 16)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("midQuietReentry.secondaryCTA")
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        // Explicitly no cinnabar / red missed-day chrome on this surface.
        .accessibilityIdentifier("midQuietReentry.sheet")
    }
}
