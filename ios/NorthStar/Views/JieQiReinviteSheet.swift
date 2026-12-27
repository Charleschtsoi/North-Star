import SwiftUI

/// Soft 「節氣新氣」 re-invite sheet after quiet days + a new 節氣 (NS-152).
///
/// Seasonal weather framing → today's Daily only. Dismissible. No missed-day
/// chrome, no streak, no paywall, no fear 忌.
struct JieQiReinviteSheet: View {
    let content: JieQiReinviteContent
    let language: AppPreferencesStore.Language
    let onContinue: () -> Void
    let onDismissLater: () -> Void

    var body: some View {
        ZStack {
            InkWashBackground()
            VStack(alignment: .leading, spacing: 0) {
                Text(JieQiReinviteCopy.string(JieQiReinviteCopy.Keys.title, language: language))
                    .font(NorthStarType.display(28, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("jieqiReinvite.title")

                if let identity = content.identityLine {
                    Text(identity)
                        .font(NorthStarType.caption(13))
                        .foregroundStyle(Color.northStarGold.opacity(0.95))
                        .tracking(1.2)
                        .padding(.top, 12)
                        .accessibilityIdentifier("jieqiReinvite.identity")
                }

                Text(content.headline)
                    .font(NorthStarType.display(20, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .padding(.top, 20)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("jieqiReinvite.headline")

                Text(content.calmLine)
                    .font(NorthStarType.body(16))
                    .foregroundStyle(Color.northStarParchment.opacity(0.88))
                    .lineSpacing(5)
                    .padding(.top, 16)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("jieqiReinvite.calmLine")

                Text(content.todaySummary)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.8))
                    .padding(.top, 20)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("jieqiReinvite.todaySummary")

                Spacer(minLength: 24)

                Button(action: onContinue) {
                    Text(JieQiReinviteCopy.string(JieQiReinviteCopy.Keys.primaryCTA, language: language))
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .accessibilityIdentifier("jieqiReinvite.primaryCTA")
                .accessibilityLabel(
                    JieQiReinviteCopy.string(JieQiReinviteCopy.Keys.primaryCTA, language: .en)
                )

                Button(action: onDismissLater) {
                    Text(JieQiReinviteCopy.string(JieQiReinviteCopy.Keys.secondaryCTA, language: language))
                        .font(NorthStarType.body(14))
                        .foregroundStyle(Color.northStarParchment.opacity(0.72))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 16)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("jieqiReinvite.secondaryCTA")
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        // Explicitly no cinnabar / missed-day chrome on this surface.
        .accessibilityIdentifier("jieqiReinvite.sheet")
    }
}
