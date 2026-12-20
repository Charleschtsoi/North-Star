import SwiftUI

/// Compact 「這句留下」 / 「已留下」 toggle near 「今日一句」 (NS-145).
///
/// Does not block first paint — sits under the lead as a quiet secondary
/// control. Private local keep only; never triggers share / 合盤.
struct DailyLineBookmarkControl: View {
    let isBookmarked: Bool
    let language: AppPreferencesStore.Language
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            Text(label)
                .font(NorthStarType.caption(12))
                .foregroundStyle(
                    isBookmarked
                        ? Color.northStarGold.opacity(0.95)
                        : Color.northStarParchment.opacity(0.62)
                )
                .tracking(1.5)
                .padding(.vertical, 6)
                .padding(.horizontal, 2)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(
            isBookmarked ? "dailyLineBookmark.kept" : "dailyLineBookmark.keep"
        )
        .accessibilityLabel(label)
        .accessibilityHint(
            language == .en
                ? (isBookmarked
                    ? DailyLineBookmark.Copy.a11yClearHintEn
                    : DailyLineBookmark.Copy.a11yKeepHintEn)
                : (isBookmarked
                    ? DailyLineBookmark.Copy.a11yClearHintZh
                    : DailyLineBookmark.Copy.a11yKeepHintZh)
        )
    }

    private var label: String {
        isBookmarked
            ? DailyLineBookmark.keptLabel(language: language)
            : DailyLineBookmark.keepLabel(language: language)
    }
}

/// Quiet glance / evening crumb for a kept 「今日一句」 (NS-145).
struct DailyLineBookmarkCrumb: View {
    let line: String
    let language: AppPreferencesStore.Language
    /// Optional dismiss for evening context; nil on glance (one-shot via store).
    var onDismiss: (() -> Void)? = nil
    let onAppearReshown: () -> Void

    @State private var didTrack = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(DailyLineBookmark.glanceLabel(language: language))
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                    .tracking(2)
                    .accessibilityIdentifier("dailyLineBookmark.crumb.label")

                Spacer(minLength: 0)

                if let onDismiss {
                    Button(action: onDismiss) {
                        Text(
                            language == .en
                                ? DailyLineBookmark.Copy.eveningDismissEn
                                : DailyLineBookmark.Copy.eveningDismissZh
                        )
                        .font(NorthStarType.caption(11))
                        .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("dailyLineBookmark.evening.dismiss")
                }
            }

            Text(line)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.88))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("dailyLineBookmark.crumb.line")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .accessibilityIdentifier("dailyLineBookmark.crumb")
        .onAppear {
            guard !didTrack else { return }
            didTrack = true
            onAppearReshown()
        }
    }
}
