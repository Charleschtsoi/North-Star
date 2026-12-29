import SwiftUI

/// First-viewport 「今日一句」 skim (NS-99).
///
/// Composition (unread Daily): lead sentence + ≤1-line support + quiet
/// 「八字 · 紫微」 peek + optional 「今日可做」 (NS-112) + soft 「今日已讀」 CTA.
/// Scores / 宜忌 stay outside this view.
struct MorningLeadView: View {
    let content: MorningLead.Content
    let language: AppPreferencesStore.Language
    let canMarkDone: Bool
    let ritualComplete: Bool
    let reduceMotion: Bool
    /// When false, parent already rendered `Text(guidance.headline)` (NS-95 prose path).
    var showsLead: Bool = true
    /// NS-141 Stage A — hide 「八字 · 紫微」 peek until Stage B.
    var showsDualPeek: Bool = true
    /// NS-154 Stage A — hide 「今日已讀」 while 「今天先到這」 is the primary done path.
    var showsMarkDone: Bool = true
    /// NS-112 — at most one soft micro-intent adjacent to 「今日已讀」.
    var microIntent: MorningMicroIntentCandidate? = nil
    var microIntentOutcome: MorningMicroIntentOutcome = .pending
    var showsMicroIntent: Bool = false
    var onMicroIntentShown: (() -> Void)? = nil
    var onMicroIntentChoose: (() -> Void)? = nil
    var onMicroIntentSkip: (() -> Void)? = nil
    let onDualPeek: () -> Void
    let onMarkDone: () -> Void
    let onLeadAppeared: (_ timeToGuidanceMs: Int) -> Void

    @State private var peekOpen = false
    @State private var appear = false
    @State private var impressionFired = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if showsLead {
                leadBlock
            } else if content.isSkeleton || content.lead.isEmpty {
                leadBlock
            }
            supportingBlock
            if showsDualPeek {
                dualPeekControl
                if peekOpen {
                    dualPeekReveal
                        .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                }
            }
            if showsMicroIntent, let microIntent {
                MorningMicroIntentView(
                    candidate: microIntent,
                    outcome: microIntentOutcome,
                    language: language,
                    onChoose: { onMicroIntentChoose?() },
                    onSkip: { onMicroIntentSkip?() },
                    onShown: { onMicroIntentShown?() }
                )
            }
            if showsMarkDone, !ritualComplete {
                markDoneButton
            }
        }
        .accessibilityIdentifier("morningLead.surface")
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 8)
        .onAppear {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.55)) {
                appear = true
            }
            fireImpressionIfNeeded()
        }
        .transaction { txn in
            if reduceMotion { txn.animation = nil }
        }
    }

    // MARK: - Blocks

    @ViewBuilder
    private var leadBlock: some View {
        if content.isSkeleton || content.lead.isEmpty {
            // Calm skeleton — identity + one line placeholders (no spinner void).
            VStack(alignment: .leading, spacing: 10) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.northStarParchment.opacity(0.12))
                    .frame(height: 28)
                    .frame(maxWidth: 220)
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.northStarParchment.opacity(0.08))
                    .frame(height: 18)
                    .frame(maxWidth: 280)
                Text(copy.skeleton)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.65))
                    .accessibilityIdentifier("morningLead.skeleton")
            }
            .accessibilityIdentifier("morningLead.leadSkeleton")
        } else {
            Text(content.lead)
                .font(NorthStarType.display(34))
                .foregroundStyle(Color.northStarParchment)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("morningLead.lead")
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var supportingBlock: some View {
        Text(content.supporting)
            .font(NorthStarType.body(16))
            .foregroundStyle(Color.northStarParchment.opacity(0.82))
            .lineLimit(1)
            .truncationMode(.tail)
            .accessibilityIdentifier("morningLead.supporting")
    }

    private var dualPeekControl: some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.28)) {
                peekOpen.toggle()
            }
            if peekOpen {
                onDualPeek()
            }
        } label: {
            HStack(spacing: 6) {
                Text(peekOpen ? copy.peekHide : copy.peekLabel)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.95))
                    .tracking(1.1)
                Image(systemName: peekOpen ? "chevron.up" : "chevron.down")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Color.northStarGold.opacity(0.75))
            }
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("morningLead.dualPeek")
        .accessibilityLabel(MorningLead.SoftCopy.peekLabelEn)
        .accessibilityHint("Reveals short BaZi and Zi Wei clauses without leaving Daily")
    }

    private var dualPeekReveal: some View {
        VStack(alignment: .leading, spacing: 10) {
            peekRow(label: language == .en ? "BaZi" : "八字", text: content.baziClause)
                .accessibilityIdentifier("morningLead.baziClause")
            peekRow(label: language == .en ? "Zi Wei" : "紫微", text: content.ziweiClause)
                .accessibilityIdentifier("morningLead.ziweiClause")
        }
        .padding(.top, 2)
        .accessibilityIdentifier("morningLead.dualPeekReveal")
    }

    private func peekRow(label: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.7))
                .tracking(1.5)
            Text(text)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var markDoneButton: some View {
        Button(action: onMarkDone) {
            Text(copy.doneCTA)
        }
        .buttonStyle(NorthStarPrimaryButtonStyle())
        .disabled(!canMarkDone || content.isSkeleton)
        .opacity(canMarkDone && !content.isSkeleton ? 1 : 0.45)
        .padding(.top, 4)
        .accessibilityIdentifier("morningLead.markDone")
        .accessibilityLabel(MorningLead.SoftCopy.doneCTAEn)
    }

    private var copy: Copy {
        Copy.resolve(language: language)
    }

    private func fireImpressionIfNeeded() {
        guard !impressionFired else { return }
        impressionFired = true
        // time_to_first_guidance_ms — 0 when lead already ready on appear.
        let ms = content.isSkeleton || content.lead.isEmpty ? -1 : 0
        onLeadAppeared(ms)
    }

    private struct Copy {
        let skeleton: String
        let peekLabel: String
        let peekHide: String
        let doneCTA: String

        static func resolve(language: AppPreferencesStore.Language) -> Copy {
            switch language {
            case .en:
                return Copy(
                    skeleton: MorningLead.SoftCopy.skeletonLeadEn,
                    peekLabel: MorningLead.SoftCopy.peekLabelEn,
                    peekHide: MorningLead.SoftCopy.peekHideEn,
                    doneCTA: MorningLead.SoftCopy.doneCTAEn
                )
            case .zhHant:
                return Copy(
                    skeleton: MorningLead.SoftCopy.skeletonLeadZh,
                    peekLabel: MorningLead.SoftCopy.peekLabelZh,
                    peekHide: MorningLead.SoftCopy.peekHideZh,
                    doneCTA: MorningLead.SoftCopy.doneCTAZh
                )
            }
        }
    }
}
