import SwiftUI

/// Kind welcome-back catch-up sheet after a quiet period (NS-65).
///
/// One primary CTA → today's Daily screen. No red broken-streak chrome,
/// no shame copy, max three highlight bullets.
struct WelcomeBackSheet: View {
    let content: WelcomeBackContent
    let language: AppPreferencesStore.Language
    let onContinue: () -> Void

    var body: some View {
        ZStack {
            InkWashBackground()
            VStack(alignment: .leading, spacing: 0) {
                Text(WelcomeBackCopy.string(WelcomeBackCopy.Keys.title, language: language))
                    .font(NorthStarType.display(28, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("welcomeBack.title")

                Text(WelcomeBackCopy.string(WelcomeBackCopy.Keys.subtitle, language: language))
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.72))
                    .padding(.top, 8)
                    .accessibilityIdentifier("welcomeBack.subtitle")

                // Today's guidance summary (not a guilt wall).
                VStack(alignment: .leading, spacing: 10) {
                    Text(content.todaySummary)
                        .font(NorthStarType.display(20, weight: .medium))
                        .foregroundStyle(Color.northStarParchment)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("welcomeBack.todaySummary")

                    if let body = content.todayBody, !body.isEmpty {
                        Text(body)
                            .font(NorthStarType.body(14))
                            .foregroundStyle(Color.northStarParchment.opacity(0.82))
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("welcomeBack.todayBody")
                    }
                }
                .padding(.top, 28)

                if !content.highlights.isEmpty {
                    Text(WelcomeBackCopy.string(WelcomeBackCopy.Keys.highlightsHeading, language: language))
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.9))
                        .tracking(2)
                        .padding(.top, 28)
                        .accessibilityIdentifier("welcomeBack.highlightsHeading")

                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(content.highlights.prefix(WelcomeBackContent.maxHighlights).enumerated()), id: \.offset) { _, line in
                            HStack(alignment: .top, spacing: 10) {
                                Text("·")
                                    .font(NorthStarType.body(15))
                                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                                Text(line)
                                    .font(NorthStarType.body(14))
                                    .foregroundStyle(Color.northStarParchment.opacity(0.88))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.top, 12)
                    .accessibilityIdentifier("welcomeBack.highlights")
                }

                Spacer(minLength: 24)

                // Exactly one primary CTA → Daily.
                Button(action: onContinue) {
                    Text(WelcomeBackCopy.string(WelcomeBackCopy.Keys.primaryCTA, language: language))
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .accessibilityIdentifier("welcomeBack.primaryCTA")
                .accessibilityLabel(
                    WelcomeBackCopy.string(WelcomeBackCopy.Keys.primaryCTA, language: .en)
                )
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        // Explicitly no red / cinnabar streak-break chrome on this surface.
        .accessibilityIdentifier("welcomeBack.sheet")
    }
}
