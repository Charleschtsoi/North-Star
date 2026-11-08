import SwiftUI
import UIKit

/// Phase-1 soft share bar for 「今日一句」 (NS-103).
///
/// Clear 繁中 labels for system share + copy. Never auto-presents the share
/// sheet. **Stories / branded PNG cards stay on NS-46** (`ShareCardPreviewButton`).
struct DailySoftShareBar: View {
    let payload: DailySoftShare.Payload
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    let onShareTap: () -> Void
    let onCopy: () -> Void
    let onShareComplete: () -> Void

    @State private var showShareSheet = false
    @State private var copiedFlash = false

    init(
        payload: DailySoftShare.Payload,
        language: AppPreferencesStore.Language = .zhHant,
        reduceMotion: Bool = false,
        onShareTap: @escaping () -> Void = {},
        onCopy: @escaping () -> Void = {},
        onShareComplete: @escaping () -> Void = {}
    ) {
        self.payload = payload
        self.language = language
        self.reduceMotion = reduceMotion
        self.onShareTap = onShareTap
        self.onCopy = onCopy
        self.onShareComplete = onShareComplete
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(copy.sectionTitle)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.85))
                .tracking(2)
                .accessibilityIdentifier("dailySoftShare.title")

            Text(copy.hint)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                Button(action: shareTapped) {
                    Label(copy.shareLabel, systemImage: "square.and.arrow.up")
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
                .accessibilityIdentifier("dailySoftShare.share")
                .accessibilityLabel(copy.shareLabel)

                Button(action: copyTapped) {
                    Label(
                        copiedFlash ? copy.copiedHint : copy.copyLabel,
                        systemImage: copiedFlash ? "checkmark" : "doc.on.doc"
                    )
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
                .accessibilityIdentifier("dailySoftShare.copy")
                .accessibilityLabel(copy.copyLabel)
            }
        }
        .accessibilityIdentifier("dailySoftShare.bar")
        // Never auto-present — sheet opens only from explicit share tap.
        .sheet(isPresented: $showShareSheet) {
            ActivityShareSheet(items: DailySoftShare.shareItems(from: payload)) {
                showShareSheet = false
                onShareComplete()
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var copy: Copy {
        Copy.resolve(language: language)
    }

    private func shareTapped() {
        onShareTap()
        showShareSheet = true
    }

    private func copyTapped() {
        UIPasteboard.general.string = payload.text
        onCopy()
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
            copiedFlash = true
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                copiedFlash = false
            }
        }
    }

    private struct Copy {
        let sectionTitle: String
        let shareLabel: String
        let copyLabel: String
        let copiedHint: String
        let hint: String

        static func resolve(language: AppPreferencesStore.Language) -> Copy {
            switch language {
            case .en:
                return Copy(
                    sectionTitle: DailySoftShare.SoftCopy.sectionTitleEn,
                    shareLabel: DailySoftShare.SoftCopy.shareLabelEn,
                    copyLabel: DailySoftShare.SoftCopy.copyLabelEn,
                    copiedHint: DailySoftShare.SoftCopy.copiedHintEn,
                    hint: DailySoftShare.SoftCopy.hintEn
                )
            case .zhHant:
                return Copy(
                    sectionTitle: DailySoftShare.SoftCopy.sectionTitleZh,
                    shareLabel: DailySoftShare.SoftCopy.shareLabelZh,
                    copyLabel: DailySoftShare.SoftCopy.copyLabelZh,
                    copiedHint: DailySoftShare.SoftCopy.copiedHintZh,
                    hint: DailySoftShare.SoftCopy.hintZh
                )
            }
        }
    }
}
