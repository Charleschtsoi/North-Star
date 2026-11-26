import SwiftUI

/// Post-lesson 「下一個好奇」 card (NS-121).
///
/// One dismissible adjacent teaser — or warm 「明天見」 farewell.
/// Bookmark writes tomorrow's lesson pointer; never auto-starts the next module.
struct ExploreNextCuriosityView: View {
    let nudge: ExploreNextCuriosityNudge
    let language: AppPreferencesStore.Language
    let onBookmark: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.headline, language: language))
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .tracking(1)
                .accessibilityIdentifier("exploreCuriosity.headline")

            Text(nudge.teaser(language: language))
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.9))
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("exploreCuriosity.teaser")

            if nudge.offersBookmark {
                Button(action: onBookmark) {
                    Text(nudge.cta(language: language))
                        .font(NorthStarType.body(15))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(NorthStarSecondaryButtonStyle())
                .accessibilityIdentifier("exploreCuriosity.bookmarkCTA")
            } else {
                Button(action: onDismiss) {
                    Text(nudge.cta(language: language))
                        .font(NorthStarType.body(15))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(NorthStarSecondaryButtonStyle())
                .accessibilityIdentifier("exploreCuriosity.farewellCTA")
            }

            Button(action: onDismiss) {
                Text(ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.dismiss, language: language))
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    .underline()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("exploreCuriosity.dismiss")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.northStarInk.opacity(0.4))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.northStarGold.opacity(0.35), lineWidth: 0.8)
                )
        )
        .accessibilityIdentifier("exploreCuriosity.card")
    }
}
