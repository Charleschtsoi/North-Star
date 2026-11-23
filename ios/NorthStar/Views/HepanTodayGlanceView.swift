import SwiftUI

/// 合盤 「今日相處」 day-bound mutual glance (NS-118).
///
/// Composition on detail: title → lead → optional tip → 「收起今日」 / 「今日已收」.
/// Free MVP always shows the full glance (no SoftPaywall teaser).
struct HepanTodayGlanceView: View {
    let content: HepanTodayGlance.Content
    let language: AppPreferencesStore.Language
    let isComplete: Bool
    let onView: () -> Void
    let onComplete: () -> Void
    let onReopen: () -> Void

    @State private var didTrackView = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.85))
                .tracking(2)
                .accessibilityIdentifier("hepan.today.sectionTitle")

            Text(grounding)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .accessibilityIdentifier("hepan.today.grounding")

            if isComplete {
                completeGlance
            } else {
                openGlance
            }

            if content.showsFull {
                Text(
                    language == .en
                        ? HepanTodayGlance.SoftCopy.freeFullNoteEn
                        : HepanTodayGlance.SoftCopy.freeFullNoteZh
                )
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.55))
                .accessibilityIdentifier("hepan.today.freeFullNote")
            }
        }
        .padding(.top, 8)
        .accessibilityIdentifier("hepan.today.detail")
        .accessibilityElement(children: .contain)
        .onAppear {
            guard !didTrackView else { return }
            didTrackView = true
            onView()
        }
    }

    private var title: String {
        language == .en
            ? HepanTodayGlance.SoftCopy.titleEn
            : HepanTodayGlance.SoftCopy.titleZh
    }

    private var grounding: String {
        language == .en
            ? HepanTodayGlance.SoftCopy.dualGroundingEn
            : HepanTodayGlance.SoftCopy.dualGroundingZh
    }

    @ViewBuilder
    private var openGlance: some View {
        Text(content.lead(language: language))
            .font(NorthStarType.display(20))
            .foregroundStyle(Color.northStarParchment)
            .accessibilityIdentifier("hepan.today.lead")

        if let tip = content.tip(language: language) {
            Text(tip)
                .font(NorthStarType.body(14))
                .foregroundStyle(Color.northStarParchment.opacity(0.8))
                .accessibilityIdentifier("hepan.today.tip")
        }

        Button {
            onComplete()
        } label: {
            Text(
                language == .en
                    ? HepanTodayGlance.SoftCopy.completeCTAEn
                    : HepanTodayGlance.SoftCopy.completeCTAZh
            )
            .font(NorthStarType.body(15, weight: .medium))
            .foregroundStyle(Color.northStarGold)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("hepan.today.completeCTA")
    }

    @ViewBuilder
    private var completeGlance: some View {
        Text(
            language == .en
                ? HepanTodayGlance.SoftCopy.completeEn
                : HepanTodayGlance.SoftCopy.completeZh
        )
        .font(NorthStarType.display(20))
        .foregroundStyle(Color.northStarParchment)
        .accessibilityIdentifier("hepan.today.completeTitle")

        Text(
            language == .en
                ? HepanTodayGlance.SoftCopy.reopenHintEn
                : HepanTodayGlance.SoftCopy.reopenHintZh
        )
        .font(NorthStarType.body(14))
        .foregroundStyle(Color.northStarParchment.opacity(0.7))
        .accessibilityIdentifier("hepan.today.reopenHint")

        Button {
            onReopen()
        } label: {
            Text(content.lead(language: language))
                .font(NorthStarType.body(14))
                .foregroundStyle(Color.northStarParchment.opacity(0.85))
                .multilineTextAlignment(.leading)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("hepan.today.reopenGlance")
        .accessibilityHint(
            language == .en
                ? HepanTodayGlance.SoftCopy.reopenHintEn
                : HepanTodayGlance.SoftCopy.reopenHintZh
        )
    }
}

/// Calm Friend-of-the-Day doorway on the 合盤 list (NS-118) — at most one,
/// dismissible, never a red unread badge or FOMO count.
struct HepanTodayListHighlightView: View {
    let highlight: HepanTodayGlance.ListHighlight
    let language: AppPreferencesStore.Language
    let onOpen: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(
                language == .en
                    ? HepanTodayGlance.SoftCopy.listHighlightTitleEn
                    : HepanTodayGlance.SoftCopy.listHighlightTitleZh
            )
            .font(NorthStarType.caption(12))
            .foregroundStyle(Color.northStarGold.opacity(0.85))
            .tracking(2)
            .accessibilityIdentifier("hepan.today.listHighlightTitle")

            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("@\(highlight.friendUsername)")
                        .font(NorthStarType.body(16, weight: .medium))
                        .foregroundStyle(Color.northStarParchment)
                    Text(highlight.leadZh)
                        .font(NorthStarType.body(14))
                        .foregroundStyle(Color.northStarParchment.opacity(0.75))
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("hepan.today.listHighlightOpen")

            Button(action: onDismiss) {
                Text(
                    language == .en
                        ? HepanTodayGlance.SoftCopy.listDismissEn
                        : HepanTodayGlance.SoftCopy.listDismissZh
                )
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarParchment.opacity(0.55))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("hepan.today.listHighlightDismiss")
        }
        .padding(.vertical, 4)
        .accessibilityIdentifier("hepan.today.listHighlight")
        // Never paint red unread badges or FOMO count chrome.
        .accessibilityElement(children: .contain)
    }
}
