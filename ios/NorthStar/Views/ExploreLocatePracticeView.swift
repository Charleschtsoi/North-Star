import SwiftUI

/// In-lesson 「找找你的盤」 guided locate (NS-107).
///
/// One highlight target, large hit targets, skip always visible.
/// No XP / timer race / leaderboard / shame loop.
struct ExploreLocatePracticeView: View {
    let step: ExploreLocateStep
    let facts: ExploreChartFacts
    let language: AppPreferencesStore.Language
    let onShown: () -> Void
    let onSuccess: () -> Void
    let onSkip: () -> Void
    let onDualPeek: () -> Void

    @State private var outcome: ExploreLocateOutcome = .idle
    @State private var showDualPeek = false
    @State private var didTrackShown = false
    @State private var dualPeekOpenedOnce = false

    private var candidates: [ExploreLocateCandidate] {
        ExploreLocateBuilder.candidates(for: step, facts: facts)
    }

    private var dualPeek: ExploreLocateDualPeek? {
        ExploreLocateBuilder.dualPeek(for: step, facts: facts)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(ExploreLocateL10n.string(ExploreLocateKeys.headline, language: language))
                .font(NorthStarType.display(22))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("exploreLocate.headline")

            Text(ExploreLocateL10n.string(ExploreLocateKeys.supporting, language: language))
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)

            // Mini chart — one system focus, one correct highlight candidate.
            LazyVGrid(
                columns: [GridItem(.flexible()), GridItem(.flexible())],
                spacing: 10
            ) {
                ForEach(candidates) { candidate in
                    Button {
                        handleTap(candidate)
                    } label: {
                        Text(candidate.label(language: language))
                            .font(NorthStarType.body(15))
                            .foregroundStyle(labelColor(for: candidate))
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .padding(.horizontal, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color.northStarInk.opacity(0.35))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(borderColor(for: candidate), lineWidth: candidate.isCorrect ? 1.5 : 0.5)
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(outcome == .found || outcome == .skipped)
                    .accessibilityIdentifier("exploreLocate.candidate.\(candidate.id)")
                }
            }
            .accessibilityIdentifier("exploreLocate.miniChart")

            if outcome == .wrongNudge {
                Text(step.hint(language: language))
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarGold.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("exploreLocate.hint")
            }

            if outcome == .found {
                Text(ExploreLocateL10n.string(ExploreLocateKeys.successLine, language: language))
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarParchment.opacity(0.75))
                    .accessibilityIdentifier("exploreLocate.success")
            }

            if outcome == .skipped {
                Text(ExploreLocateL10n.string(ExploreLocateKeys.skippedLine, language: language))
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    .accessibilityIdentifier("exploreLocate.skipped")
            }

            HStack(spacing: 16) {
                Button(action: handleFound) {
                    Text(ExploreLocateL10n.string(ExploreLocateKeys.foundCTA, language: language))
                        .font(NorthStarType.caption(13))
                        .foregroundStyle(Color.northStarGold)
                        .underline()
                }
                .buttonStyle(.plain)
                .disabled(outcome == .found || outcome == .skipped)
                .accessibilityIdentifier("exploreLocate.foundCTA")

                Button(action: handleSkip) {
                    Text(ExploreLocateL10n.string(ExploreLocateKeys.skipCTA, language: language))
                        .font(NorthStarType.caption(13))
                        .foregroundStyle(Color.northStarParchment.opacity(0.55))
                        .underline()
                }
                .buttonStyle(.plain)
                .disabled(outcome == .found || outcome == .skipped)
                .accessibilityIdentifier("exploreLocate.skipCTA")
            }

            // Dual peek at most once when NS-69 dual mapping exists — never forced.
            if step.offersDualPeek, dualPeek != nil, !dualPeekOpenedOnce {
                Button {
                    dualPeekOpenedOnce = true
                    showDualPeek = true
                    onDualPeek()
                } label: {
                    Text(ExploreLocateL10n.string(ExploreLocateKeys.dualPeekCTA, language: language))
                        .font(NorthStarType.caption(13))
                        .foregroundStyle(Color.northStarGold.opacity(0.85))
                        .underline()
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("exploreLocate.dualPeekCTA")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.northStarInk.opacity(0.28))
        )
        .accessibilityIdentifier("exploreLocate.section")
        .onAppear {
            guard !didTrackShown else { return }
            didTrackShown = true
            onShown()
        }
        .sheet(isPresented: $showDualPeek) {
            dualPeekSheet
        }
    }

    @ViewBuilder
    private var dualPeekSheet: some View {
        if let peek = dualPeek {
            ZStack {
                InkWashBackground(accent: .northStarGold)
                VStack(alignment: .leading, spacing: 16) {
                    Text(ExploreLocateL10n.string(ExploreLocateKeys.dualPeekTitle, language: language))
                        .font(NorthStarType.display(24))
                        .foregroundStyle(Color.northStarParchment)
                    Text(peek.title(language: language))
                        .font(NorthStarType.body(16))
                        .foregroundStyle(Color.northStarGold.opacity(0.9))
                    Text(peek.body(language: language))
                        .font(NorthStarType.body(15))
                        .foregroundStyle(Color.northStarParchment.opacity(0.85))
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(language == .en
                         ? "About \(peek.budgetSeconds)s · not a second lesson"
                         : "約 \(peek.budgetSeconds) 秒 · 不是第二課")
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarParchment.opacity(0.5))
                    Spacer()
                    Button {
                        showDualPeek = false
                    } label: {
                        Text(ExploreLocateL10n.string(ExploreLocateKeys.dualPeekClose, language: language))
                    }
                    .buttonStyle(NorthStarPrimaryButtonStyle())
                    .accessibilityIdentifier("exploreLocate.dualPeekClose")
                }
                .padding(24)
            }
            .presentationDetents([.medium])
            .accessibilityIdentifier("exploreLocate.dualPeekSheet")
        }
    }

    private func handleTap(_ candidate: ExploreLocateCandidate) {
        let next = ExploreLocatePractice.outcome(tapping: candidate, current: outcome)
        outcome = next
        if next == .found {
            onSuccess()
        }
    }

    private func handleFound() {
        let next = ExploreLocatePractice.confirmFound(current: outcome)
        guard next == .found, outcome != .found else { return }
        outcome = next
        onSuccess()
    }

    private func handleSkip() {
        let next = ExploreLocatePractice.skip(current: outcome)
        guard next == .skipped else { return }
        outcome = next
        onSkip()
    }

    private func borderColor(for candidate: ExploreLocateCandidate) -> Color {
        if outcome == .found, candidate.isCorrect {
            return Color.northStarGold
        }
        if candidate.isCorrect {
            return Color.northStarGold.opacity(0.45)
        }
        return Color.northStarParchment.opacity(0.15)
    }

    private func labelColor(for candidate: ExploreLocateCandidate) -> Color {
        if outcome == .found, candidate.isCorrect {
            return Color.northStarGold
        }
        return Color.northStarParchment.opacity(0.9)
    }
}
