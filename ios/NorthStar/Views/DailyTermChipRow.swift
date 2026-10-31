import SwiftUI

/// Horizontal jargon chips under Daily insight prose (NS-95).
///
/// Cap is applied upstream by ``DailyTermChipMatcher``. No badge counts,
/// no auto-open next term.
struct DailyTermChipRow: View {
    let chips: [DailyTermChip]
    let language: AppPreferencesStore.Language
    let onTap: (DailyTermChip) -> Void

    var body: some View {
        if !chips.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(DailyTermChipL10n.string(DailyTermChipKeys.sheetTitlePrefix, language: language))
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarGold.opacity(0.75))
                    .tracking(2)
                    .accessibilityHidden(true)

                FlowChipLayout(spacing: 8) {
                    ForEach(chips) { chip in
                        Button {
                            onTap(chip)
                        } label: {
                            Text(chip.display)
                                .font(NorthStarType.caption(13))
                                .foregroundStyle(Color.northStarParchment.opacity(0.92))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .overlay(
                                    Capsule(style: .continuous)
                                        .stroke(Color.northStarGold.opacity(0.45), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("dailyTerm.chip.\(chip.glossaryKey)")
                        .accessibilityLabel(DailyTermChipL10n.accessibilityChipLabel(term: chip.display))
                        .accessibilityAddTraits(.isButton)
                    }
                }
            }
            .accessibilityIdentifier("dailyTerm.chipRow")
            .accessibilityElement(children: .contain)
        }
    }
}

/// Simple wrapping layout for term chips (no LazyVGrid dependency).
private struct FlowChipLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var height: CGFloat = 0

        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            height = max(height, y + rowHeight)
        }
        return CGSize(width: maxWidth.isFinite ? maxWidth : x, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            sub.place(
                at: CGPoint(x: x, y: y),
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
