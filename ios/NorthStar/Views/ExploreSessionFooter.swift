import SwiftUI

/// Shared Explore micro-explain footer (NS-149).
///
/// Primary ink button 「這一頁夠了」 — ends this page, returns to entry context,
/// never auto-pushes the next lesson. Optional secondary 「下一個好奇」 is a
/// text link only (no red unread badge / XP chrome).
struct ExploreSessionFooter: View {
    let language: AppPreferencesStore.Language
    let onEnough: () -> Void
    /// Optional NS-121-style adjacent curiosity — shown only when provided.
    var curiosityTitle: String? = nil
    var onCuriosity: (() -> Void)? = nil
    var onCuriosityDismiss: (() -> Void)? = nil
    var enoughAccessibilityId: String = "exploreSession.enoughCTA"
    var curiosityAccessibilityId: String = "exploreSession.curiosityCTA"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button(action: onEnough) {
                Text(ExploreSessionClose.SoftCopy.enough(language: language))
                    .font(NorthStarType.body(16))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .accessibilityIdentifier(enoughAccessibilityId)
            .accessibilityLabel(ExploreSessionClose.SoftCopy.enoughEn)

            if let curiosityTitle, let onCuriosity {
                VStack(alignment: .leading, spacing: 8) {
                    Text(ExploreSessionClose.SoftCopy.curiosity(language: language))
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.85))
                        .tracking(1.2)
                        .accessibilityIdentifier("exploreSession.curiosityHeadline")

                    Button(action: onCuriosity) {
                        Text(curiosityTitle)
                            .font(NorthStarType.caption(13))
                            .foregroundStyle(Color.northStarParchment.opacity(0.75))
                            .underline()
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(curiosityAccessibilityId)
                    .accessibilityLabel(ExploreSessionClose.SoftCopy.curiosityEn)

                    if let onCuriosityDismiss {
                        Button(action: onCuriosityDismiss) {
                            Text(
                                ExploreSessionClose.SoftCopy.curiosityDismiss(language: language)
                            )
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(Color.northStarParchment.opacity(0.5))
                            .underline()
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("exploreSession.curiosityDismiss")
                    }
                }
                .accessibilityIdentifier("exploreSession.curiositySlot")
            }
        }
        .accessibilityIdentifier("exploreSession.footer")
    }
}
