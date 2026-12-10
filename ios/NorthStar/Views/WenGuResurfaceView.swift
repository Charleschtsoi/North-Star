import SwiftUI

/// Quiet 「溫故 · 你學過」 chip under Daily 「今日一句」 (NS-135).
///
/// At most one day-bound surface. Tap opens a finite refresh sheet — never a stack,
/// quiz, or push. Recognition / anticipation copy only.
struct WenGuResurfaceChip: View {
    let candidate: WenGuResurface.Candidate
    let language: AppPreferencesStore.Language
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                Text(chipLabel)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.95))
                    .tracking(1.5)
                Text(candidate.display(language: language))
                    .font(NorthStarType.body(15, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.northStarParchment.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.northStarGold.opacity(0.28), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("wengu.chip")
        .accessibilityLabel(accessibilityLabel)
    }

    private var chipLabel: String {
        language == .en ? WenGuResurface.SoftCopy.chipEn : WenGuResurface.SoftCopy.chipZh
    }

    private var accessibilityLabel: String {
        "\(chipLabel) · \(candidate.display(language: .en))"
    }
}

/// Finite 溫故 sheet: 白話 refresh + optional 「再看術語」 + 「先回到今日」 (NS-135).
struct WenGuResurfaceSheet: View {
    let candidate: WenGuResurface.Candidate
    let language: AppPreferencesStore.Language
    let onReturnDaily: () -> Void
    let onSeeTerms: (() -> Void)?
    let onMute: (() -> Void)?

    @ObservedObject private var depthPreference = ProgressiveExplain.DepthPreference.shared
    @State private var showTerms = false

    private var progressive: ProgressiveExplain.Content {
        let explain = DailyTermExplain(
            title: candidate.display(language: .zhHant),
            explainZh: candidate.plainZh,
            explainEn: candidate.plainEn,
            groundingZh: WenGuResurface.SoftCopy.recognitionNoteZh,
            groundingEn: WenGuResurface.SoftCopy.recognitionNoteEn,
            glossaryKey: candidate.termId,
            exploreModuleId: candidate.exploreModuleId,
            isMissingStub: false
        )
        return ProgressiveExplain.fromDailyTerm(explain)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.northStarInk.ignoresSafeArea()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        Text(titleLabel)
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(Color.northStarGold.opacity(0.85))
                            .tracking(2)
                            .accessibilityIdentifier("wengu.sheet.title")

                        Text(WenGuResurface.SoftCopy.recognitionNoteZh)
                            .font(NorthStarType.caption(13))
                            .foregroundStyle(Color.northStarParchment.opacity(0.55))
                            .accessibilityIdentifier("wengu.sheet.recognition")

                        if showTerms {
                            ProgressiveExplainCard(
                                content: progressive,
                                language: language,
                                depthPreference: depthPreference,
                                onExpand: { _ in
                                    LearnedTermStore.markLearned(candidate.termId)
                                },
                                titleAccessibilityId: "wengu.sheet.termTitle",
                                plainAccessibilityId: "wengu.sheet.termPlain"
                            )
                            .accessibilityIdentifier("wengu.sheet.progressive")
                        } else {
                            Text(candidate.plain(language: language))
                                .font(NorthStarType.body(16))
                                .foregroundStyle(Color.northStarParchment.opacity(0.92))
                                .lineSpacing(5)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("wengu.sheet.plain")
                        }

                        // Primary — return to Daily (auto-dismiss path).
                        Button(action: onReturnDaily) {
                            Text(returnLabel)
                        }
                        .buttonStyle(NorthStarPrimaryButtonStyle())
                        .accessibilityIdentifier("wengu.sheet.returnDaily")

                        // Optional 「再看術語」 — reuses NS-134 progressive expand in place.
                        if !showTerms {
                            Button {
                                showTerms = true
                                depthPreference.record(.terms)
                                onSeeTerms?()
                            } label: {
                                Text(termsAgainLabel)
                                    .font(NorthStarType.caption(13))
                                    .foregroundStyle(Color.northStarGold.opacity(0.9))
                                    .underline()
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("wengu.sheet.seeTerms")
                        }

                        if let onMute {
                            Button(action: onMute) {
                                Text(muteLabel)
                                    .font(NorthStarType.caption(12))
                                    .foregroundStyle(Color.northStarParchment.opacity(0.45))
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("wengu.sheet.mute")
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 12)
                    .padding(.bottom, 36)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(returnLabel) { onReturnDaily() }
                        .accessibilityIdentifier("wengu.sheet.toolbarReturn")
                }
            }
        }
        .accessibilityIdentifier("wengu.sheet")
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var titleLabel: String {
        language == .en ? WenGuResurface.SoftCopy.sheetTitleEn : WenGuResurface.SoftCopy.sheetTitleZh
    }

    private var returnLabel: String {
        language == .en ? WenGuResurface.SoftCopy.returnEn : WenGuResurface.SoftCopy.returnZh
    }

    private var termsAgainLabel: String {
        language == .en ? WenGuResurface.SoftCopy.termsAgainEn : WenGuResurface.SoftCopy.termsAgainZh
    }

    private var muteLabel: String {
        language == .en ? WenGuResurface.SoftCopy.muteEn : WenGuResurface.SoftCopy.muteZh
    }
}
