import SwiftUI

/// Cold-launch resume surface for mid-onboarding drafts (NS-122).
///
/// Primary 「接著排盤」 restores fields; quieter 「重新開始」 discards without guilt.
/// Never requests notifications, Apple Sign In, or friends.
struct OnboardingDraftResumeView: View {
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    let onContinue: () -> Void
    let onRestart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            Spacer(minLength: 40)
            BrandMark(size: 56)
            Text(OnboardingDraftL10n.string(OnboardingDraftKeys.headline, language: language))
                .font(NorthStarType.display(36))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("onboardingDraft.headline")
            Text(OnboardingDraftL10n.string(OnboardingDraftKeys.supporting, language: language))
                .font(NorthStarType.body(16))
                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                .lineSpacing(4)
                .accessibilityIdentifier("onboardingDraft.supporting")

            Spacer(minLength: 24)

            Button(action: onContinue) {
                Text(OnboardingDraftL10n.string(OnboardingDraftKeys.primaryCTA, language: language))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .accessibilityLabel(
                OnboardingDraftL10n.string(OnboardingDraftKeys.primaryCTA, language: language)
            )
            .accessibilityIdentifier("onboardingDraft.continueCTA")

            Button(action: onRestart) {
                Text(OnboardingDraftL10n.string(OnboardingDraftKeys.restartCTA, language: language))
                    .font(NorthStarType.body(16, weight: .medium))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .accessibilityLabel(
                OnboardingDraftL10n.string(OnboardingDraftKeys.restartCTA, language: language)
            )
            .accessibilityIdentifier("onboardingDraft.restartCTA")

            Spacer(minLength: 16)
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: language)
    }
}

#Preview {
    ZStack {
        InkWashBackground(accent: .northStarGold)
        OnboardingDraftResumeView(
            language: .zhHant,
            reduceMotion: false,
            onContinue: {},
            onRestart: {}
        )
    }
    .preferredColorScheme(.dark)
}
