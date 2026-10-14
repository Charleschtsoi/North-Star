import SwiftUI

/// Compatibility-detail 「今日可聊」 card (NS-67).
///
/// Shows 1–2 dual-system conversation starters with an optional share sheet
/// that includes prompt text only (no scores / ranking).
struct HepanConversationPromptCard: View {
    let bundle: HepanConversationPromptBundle
    let language: AppPreferencesStore.Language
    let onView: () -> Void
    let onShare: () -> Void

    @State private var didTrackView = false
    @State private var showShareSheet = false

    init(
        bundle: HepanConversationPromptBundle,
        language: AppPreferencesStore.Language = .zhHant,
        onView: @escaping () -> Void = {},
        onShare: @escaping () -> Void = {}
    ) {
        self.bundle = bundle
        self.language = language
        self.onView = onView
        self.onShare = onShare
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(HepanConversationPromptL10n.string(HepanConversationPromptKeys.title, language: language))
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .tracking(3)
                .accessibilityIdentifier("hepanPrompt.title")

            Text(HepanConversationPromptL10n.string(HepanConversationPromptKeys.subtitle, language: language))
                .font(NorthStarType.body(13))
                .foregroundStyle(Color.northStarParchment.opacity(0.65))
                .fixedSize(horizontal: false, vertical: true)

            ForEach(Array(bundle.prompts.enumerated()), id: \.element.id) { index, prompt in
                Text(prompt.text(language: language))
                    .font(index == 0 ? NorthStarType.display(20, weight: .medium) : NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(index == 0 ? 1 : 0.88))
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("hepanPrompt.line.\(index)")
            }

            Text(HepanConversationPromptL10n.string(HepanConversationPromptKeys.shareHint, language: language))
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))

            Button(action: shareTapped) {
                Text(HepanConversationPromptL10n.string(HepanConversationPromptKeys.share, language: language))
                    .font(NorthStarType.body(15, weight: .medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .foregroundStyle(Color.northStarParchment)
                    .overlay(
                        Rectangle()
                            .stroke(Color.northStarGold.opacity(0.35), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("hepanPrompt.share")
        }
        .padding(.top, 4)
        .onAppear(perform: trackViewIfNeeded)
        .sheet(isPresented: $showShareSheet) {
            ActivityShareSheet(items: [bundle.shareText]) {
                showShareSheet = false
            }
            .presentationDetents([.medium, .large])
        }
    }

    private func trackViewIfNeeded() {
        guard !didTrackView else { return }
        didTrackView = true
        onView()
    }

    private func shareTapped() {
        onShare()
        showShareSheet = true
    }
}
