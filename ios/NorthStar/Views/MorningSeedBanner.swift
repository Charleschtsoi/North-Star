import SwiftUI

/// Calm secondary line 「昨夜所念」 on unread Daily first-open (NS-140).
///
/// Shown once under identity / 「今日一句」, above scores. Tap dismisses.
/// Zero chrome when no seed — never an empty placeholder nag.
struct MorningSeedBanner: View {
    let text: String
    let language: AppPreferencesStore.Language
    let onAppearShown: () -> Void
    let onDismiss: () -> Void

    @State private var didTrackShown = false

    var body: some View {
        Button(action: onDismiss) {
            VStack(alignment: .leading, spacing: 6) {
                Text(label)
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                    .tracking(2)
                    .accessibilityIdentifier("morningSeed.label")

                Text(text)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.88))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("morningSeed.text")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .background(Color.northStarInk.opacity(0.28))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.northStarGold.opacity(0.22), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("morningSeed.banner")
        .accessibilityHint(language == .en ? "Dismisses the note" : "點一下即可收起")
        .onAppear {
            guard !didTrackShown else { return }
            didTrackShown = true
            onAppearShown()
        }
    }

    private var label: String {
        language == .en ? MorningSeed.Copy.labelEn : MorningSeed.Copy.labelZh
    }
}
