import SwiftUI

/// Explore 「同一件事 · 兩種說法」 life-theme bridge card (NS-148).
///
/// Finite session: plain question → dual 白話 panels → optional NS-134 「想學再說」
/// → primary chart handoff / secondary Daily. Adjacent nudge only after explicit close.
struct DualThemeBridgeView: View {
    let card: DualThemeBridge.Card
    let language: AppPreferencesStore.Language
    let natal: DualThemeBridge.NatalTerms
    let onOpenChart: () -> Void
    let onReturnDaily: () -> Void
    let onClose: (_ completed: Bool) -> Void
    let onOpen: () -> Void
    let onComplete: () -> Void
    let onExpandTerms: () -> Void

    @State private var didTrackOpen = false
    @State private var didTrackComplete = false
    @State private var showTermsExpand = false
    @State private var openedAt = Date()

    private var progressive: ProgressiveExplain.Content {
        DualThemeBridge.progressiveContent(for: card, natal: natal)
    }

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    questionBlock
                    dualPanels
                    complementNote
                    termsDisclosure
                    ctaRow
                    // NS-149 — shared finite close; never auto-opens next theme.
                    ExploreSessionFooter(
                        language: language,
                        onEnough: handleEnough,
                        enoughAccessibilityId: "exploreBridge.closeCTA"
                    )
                }
                .padding(.horizontal, 22)
                .padding(.top, 16)
                .padding(.bottom, 40)
            }
        }
        .navigationBarHidden(true)
        .accessibilityIdentifier("exploreBridge.detail")
        .onAppear {
            openedAt = Date()
            if !didTrackOpen {
                didTrackOpen = true
                onOpen()
            }
            // Both panels are always painted — mark dual-panel complete once.
            if !didTrackComplete {
                didTrackComplete = true
                DualThemeBridgeProgressStore.markCompleted(card.themeId)
                onComplete()
            }
        }
    }

    private func handleEnough() {
        AnalyticsService.shared.trackExplorePageClose(
            surface: ExploreSessionClose.Surface.bridge.analyticsValue,
            entryContext: ExploreSessionClose.EntryContext.explore.analyticsValue,
            secondsOpen: ExploreSessionClose.elapsedSeconds(since: openedAt),
            glossaryKey: card.themeId.rawValue
        )
        onClose(true)
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(copy.sectionTitle)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.95))
                .tracking(1.4)
                .accessibilityIdentifier("exploreBridge.sectionTitle")
            Text(card.themeId.titleZh)
                .font(NorthStarType.display(28))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("exploreBridge.themeTitle")
            Text(copy.freeNote)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .accessibilityIdentifier("exploreBridge.freeNote")
        }
    }

    private var questionBlock: some View {
        Text(card.plainQuestion(language: language))
            .font(NorthStarType.display(22))
            .foregroundStyle(Color.northStarParchment)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("exploreBridge.question")
    }

    private var dualPanels: some View {
        VStack(alignment: .leading, spacing: 16) {
            panel(
                label: copy.baziPanel,
                text: card.baziPlain(language: language),
                identifier: "exploreBridge.baziPanel"
            )
            panel(
                label: copy.ziweiPanel,
                text: card.ziweiPlain(language: language),
                identifier: "exploreBridge.ziweiPanel"
            )
        }
        .accessibilityIdentifier("exploreBridge.dualPanels")
    }

    private func panel(label: String, text: String, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.75))
                .tracking(1.2)
            Text(text)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.9))
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier(identifier)
    }

    private var complementNote: some View {
        Text(copy.complementNote)
            .font(NorthStarType.caption(13))
            .foregroundStyle(Color.northStarParchment.opacity(0.65))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("exploreBridge.complementNote")
    }

    private var termsDisclosure: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                let willExpand = !showTermsExpand
                showTermsExpand = willExpand
                if willExpand {
                    onExpandTerms()
                    ProgressiveExplain.DepthPreference.shared.record(.terms)
                } else {
                    ProgressiveExplain.DepthPreference.shared.record(.plain)
                }
            } label: {
                Text(
                    showTermsExpand
                        ? (language == .en
                            ? ProgressiveExplain.SoftCopy.collapseEn
                            : ProgressiveExplain.SoftCopy.collapseZh)
                        : copy.expand
                )
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .underline()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("exploreBridge.expandTerms")
            .accessibilityLabel(DualThemeBridge.SoftCopy.expandEn)

            // NS-134 in-place expand — natal-tied 術語 only; never a full star dump / article feed.
            if showTermsExpand {
                ForEach(progressive.termDetails) { detail in
                    termBlock(detail)
                }
            }
        }
        .accessibilityIdentifier("exploreBridge.termsCard")
    }

    private func termBlock(_ detail: ProgressiveExplain.TermDetail) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(detail.system.labelZh)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.7))
                .tracking(1.2)
            Text(detail.term(language: language))
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.92))
            Text(detail.mechanic(language: language))
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarParchment.opacity(0.65))
                .fixedSize(horizontal: false, vertical: true)
            if let placement = detail.placement(language: language) {
                Text(placement)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    .accessibilityIdentifier("exploreBridge.placement.\(detail.system.rawValue)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
        .accessibilityIdentifier("exploreBridge.term.\(detail.system.rawValue)")
    }

    private var ctaRow: some View {
        VStack(spacing: 12) {
            Button(action: onOpenChart) {
                Text(copy.primaryCTA)
                    .font(NorthStarType.body(16))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .accessibilityIdentifier("exploreBridge.primaryChartCTA")
            .accessibilityLabel(DualThemeBridge.SoftCopy.primaryCTAEn)

            Button(action: onReturnDaily) {
                Text(copy.secondaryDaily)
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarParchment.opacity(0.7))
                    .underline()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("exploreBridge.secondaryDailyCTA")
            .accessibilityLabel(DualThemeBridge.SoftCopy.secondaryDailyEn)
        }
    }

    private var copy: Copy {
        Copy.resolve(language: language)
    }

    private struct Copy {
        let sectionTitle: String
        let freeNote: String
        let baziPanel: String
        let ziweiPanel: String
        let complementNote: String
        let expand: String
        let primaryCTA: String
        let secondaryDaily: String

        static func resolve(language: AppPreferencesStore.Language) -> Copy {
            switch language {
            case .en:
                return Copy(
                    sectionTitle: DualThemeBridge.SoftCopy.sectionTitleEn,
                    freeNote: DualThemeBridge.SoftCopy.freeNoteEn,
                    baziPanel: DualThemeBridge.SoftCopy.baziPanelEn,
                    ziweiPanel: DualThemeBridge.SoftCopy.ziweiPanelEn,
                    complementNote: DualThemeBridge.SoftCopy.complementNoteEn,
                    expand: DualThemeBridge.SoftCopy.expandEn,
                    primaryCTA: DualThemeBridge.SoftCopy.primaryCTAEn,
                    secondaryDaily: DualThemeBridge.SoftCopy.secondaryDailyEn
                )
            case .zhHant:
                return Copy(
                    sectionTitle: DualThemeBridge.SoftCopy.sectionTitleZh,
                    freeNote: DualThemeBridge.SoftCopy.freeNoteZh,
                    baziPanel: DualThemeBridge.SoftCopy.baziPanelZh,
                    ziweiPanel: DualThemeBridge.SoftCopy.ziweiPanelZh,
                    complementNote: DualThemeBridge.SoftCopy.complementNoteZh,
                    expand: DualThemeBridge.SoftCopy.expandZh,
                    primaryCTA: DualThemeBridge.SoftCopy.primaryCTAZh,
                    secondaryDaily: DualThemeBridge.SoftCopy.secondaryDailyZh
                )
            }
        }
    }
}

/// Entry row on Explore hub under 「同一件事 · 兩種說法」 (NS-148).
struct DualThemeBridgeSection: View {
    let language: AppPreferencesStore.Language
    let onOpen: (DualThemeBridge.Card) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(NorthStarType.display(22))
                    .foregroundStyle(Color.northStarParchment)
                Text(subtitle)
                    .font(NorthStarType.body(14))
                    .foregroundStyle(Color.northStarParchment.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }

            ForEach(DualThemeBridge.catalog) { card in
                Button {
                    onOpen(card)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(card.themeId.titleZh)
                                .font(NorthStarType.body(16))
                                .foregroundStyle(Color.northStarParchment)
                            Text(card.plainQuestionZh)
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(Color.northStarParchment.opacity(0.55))
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "arrow.right")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color.northStarCinnabar.opacity(0.85))
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .stroke(Color.northStarParchment.opacity(0.22), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("exploreBridge.theme.\(card.themeId.rawValue)")
            }
        }
        .accessibilityIdentifier("exploreBridge.section")
    }

    private var title: String {
        language == .en
            ? DualThemeBridge.SoftCopy.sectionTitleEn
            : DualThemeBridge.SoftCopy.sectionTitleZh
    }

    private var subtitle: String {
        language == .en
            ? DualThemeBridge.SoftCopy.sectionSubtitleEn
            : DualThemeBridge.SoftCopy.sectionSubtitleZh
    }
}

/// Optional adjacent nudge after explicit bridge close (NS-121-style; never autoplay).
struct DualThemeBridgeNudgeView: View {
    let next: DualThemeBridge.Card
    let language: AppPreferencesStore.Language
    let onOpen: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(
                language == .en
                    ? DualThemeBridge.SoftCopy.nudgeHeadlineEn
                    : DualThemeBridge.SoftCopy.nudgeHeadlineZh
            )
            .font(NorthStarType.caption(12))
            .foregroundStyle(Color.northStarGold.opacity(0.9))
            .tracking(1)

            Text(next.plainQuestion(language: language))
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)

            Button(action: onOpen) {
                Text(next.themeId.titleZh)
                    .font(NorthStarType.body(15))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(NorthStarSecondaryButtonStyle())
            .accessibilityIdentifier("exploreBridge.nudgeOpen")

            Button(action: onDismiss) {
                Text(
                    language == .en
                        ? DualThemeBridge.SoftCopy.nudgeDismissEn
                        : DualThemeBridge.SoftCopy.nudgeDismissZh
                )
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarParchment.opacity(0.55))
                .underline()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("exploreBridge.nudgeDismiss")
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
        .accessibilityIdentifier("exploreBridge.nudge")
    }
}
