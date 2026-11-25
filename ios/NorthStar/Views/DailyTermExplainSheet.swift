import SwiftUI

/// Finite 「這是什麼」 explain sheet opened from a Daily term chip (NS-95).
///
/// Always dismissible. No auto-chain to the next term. No paywall on first open.
struct DailyTermExplainSheet: View {
    let explain: DailyTermExplain
    let language: AppPreferencesStore.Language
    let onDismiss: () -> Void
    let onLearnMore: (() -> Void)?

    var body: some View {
        NavigationStack {
            ZStack {
                Color.northStarInk.ignoresSafeArea()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        Text(DailyTermChipL10n.string(DailyTermChipKeys.sheetTitlePrefix, language: language))
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(Color.northStarGold.opacity(0.85))
                            .tracking(2)
                            .accessibilityIdentifier("dailyTerm.sheet.prefix")

                        Text(explain.title)
                            .font(NorthStarType.display(28))
                            .foregroundStyle(Color.northStarParchment)
                            .accessibilityIdentifier("dailyTerm.sheet.title")

                        Text(explain.explain(language: language))
                            .font(NorthStarType.body(17))
                            .foregroundStyle(Color.northStarParchment.opacity(0.9))
                            .lineSpacing(6)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("dailyTerm.sheet.explain")

                        if let grounding = explain.grounding(language: language) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(DailyTermChipL10n.string(DailyTermChipKeys.groundingLabel, language: language))
                                    .font(NorthStarType.caption(12))
                                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                                    .tracking(1.5)
                                Text(grounding)
                                    .font(NorthStarType.body(15))
                                    .foregroundStyle(Color.northStarParchment.opacity(0.88))
                                    .lineSpacing(4)
                            }
                            .accessibilityIdentifier("dailyTerm.sheet.grounding")
                        }

                        // Primary dismiss — keeps morning ritual closable (NS-78).
                        Button(action: onDismiss) {
                            Text(DailyTermChipL10n.string(DailyTermChipKeys.dismiss, language: language))
                        }
                        .buttonStyle(NorthStarPrimaryButtonStyle())
                        .accessibilityIdentifier("dailyTerm.sheet.dismiss")

                        // Secondary Explore handoff — never a paywall gate.
                        if let onLearnMore {
                            Button(action: onLearnMore) {
                                Text(DailyTermChipL10n.learnMoreCTA(language: language))
                                    .font(NorthStarType.caption(13))
                                    .foregroundStyle(Color.northStarGold.opacity(0.9))
                                    .underline()
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("dailyTerm.sheet.learnMore")
                            .accessibilityLabel(DailyTermChipL10n.learnMoreCTA(language: .en))
                        }

                        // NS-120 — finite 「問問你的盤」 after term explain.
                        ChartQAPanelView(
                            entryId: "term.\(explain.glossaryKey)",
                            entryKind: .termChip,
                            facts: ChartQAFactsDTO(
                                dualIdentity: explain.groundingZh,
                                starFocus: explain.title
                            ),
                            contextKey: explain.glossaryKey,
                            language: language,
                            onExploreLessonHint: onLearnMore
                        )
                        .accessibilityIdentifier("dailyTerm.sheet.chartQA")

                        // First explain is always free — no entitlement gate, no unread badge.
                        EmptyView()
                            .accessibilityIdentifier("dailyTerm.sheet.freeExplain")
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 12)
                    .padding(.bottom, 36)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(DailyTermChipL10n.string(DailyTermChipKeys.dismiss, language: language)) {
                        onDismiss()
                    }
                    .accessibilityIdentifier("dailyTerm.sheet.toolbarDismiss")
                }
            }
        }
        .accessibilityIdentifier("dailyTerm.sheet")
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
