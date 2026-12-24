import SwiftUI

/// Finite 「這是什麼」 explain sheet opened from a Daily term chip (NS-95 + NS-134 + NS-149).
///
/// Defaults to 白話 via ``ProgressiveExplainCard``; 「想學再說」 expands in place.
/// Primary 「這一頁夠了」 returns to Daily — never auto-chains the next term.
struct DailyTermExplainSheet: View {
    let explain: DailyTermExplain
    let language: AppPreferencesStore.Language
    let onDismiss: () -> Void
    let onLearnMore: (() -> Void)?

    @ObservedObject private var depthPreference = ProgressiveExplain.DepthPreference.shared
    @State private var openedAt = Date()

    private var progressive: ProgressiveExplain.Content {
        ProgressiveExplain.fromDailyTerm(explain)
    }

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

                        ProgressiveExplainCard(
                            content: progressive,
                            language: language,
                            depthPreference: depthPreference,
                            onExpand: { system in
                                // NS-135 — NS-134 術語 expand marks the term learned.
                                LearnedTermStore.markLearned(explain.glossaryKey)
                                AnalyticsService.shared.trackExplainExpand(
                                    surface: "daily_term",
                                    glossaryKey: explain.glossaryKey,
                                    system: system?.rawValue
                                )
                            },
                            onOpenGlossary: { _ in onLearnMore?() },
                            onOpenExplorePath: { _ in onLearnMore?() },
                            onDisappearCard: { seconds in
                                AnalyticsService.shared.trackExplainTimeOnCard(
                                    surface: "daily_term",
                                    seconds: seconds
                                )
                            },
                            titleAccessibilityId: "dailyTerm.sheet.title",
                            plainAccessibilityId: "dailyTerm.sheet.explain"
                        )
                        .accessibilityIdentifier("dailyTerm.sheet.progressive")

                        // NS-95 always-visible 「在你盤上」 crumb; NS-134 術語 expand adds mechanic.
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

                        // NS-149 — shared finite close; returns to Daily entry context.
                        ExploreSessionFooter(
                            language: language,
                            onEnough: handleEnough,
                            enoughAccessibilityId: "dailyTerm.sheet.dismiss"
                        )

                        // Secondary Explore handoff — never a paywall gate / unread badge.
                        if let onLearnMore {
                            Button(action: {
                                AnalyticsService.shared.trackExplainReturnExplore24h(
                                    surface: "daily_term",
                                    glossaryKey: explain.glossaryKey
                                )
                                onLearnMore()
                            }) {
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
                    Button(ExploreSessionClose.SoftCopy.enough(language: language)) {
                        handleEnough()
                    }
                    .accessibilityIdentifier("dailyTerm.sheet.toolbarDismiss")
                }
            }
        }
        .accessibilityIdentifier("dailyTerm.sheet")
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear { openedAt = Date() }
    }

    private func handleEnough() {
        AnalyticsService.shared.trackExplorePageClose(
            surface: ExploreSessionClose.Surface.dailyTerm.analyticsValue,
            entryContext: ExploreSessionClose.EntryContext.daily.analyticsValue,
            secondsOpen: ExploreSessionClose.elapsedSeconds(since: openedAt),
            glossaryKey: explain.glossaryKey
        )
        onDismiss()
    }
}
