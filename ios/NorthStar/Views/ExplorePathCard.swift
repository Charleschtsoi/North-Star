import SwiftUI

/// Explore hub card — progressive 「循序命理學堂」 path list (NS-68).
///
/// Shows finite modules in fixed order with one 「今日可學的一小步」 cue.
/// Does not replace NS-47 命理學堂 glossary.
struct ExplorePathCard: View {
    let rows: [ExplorePathRow]
    let language: AppPreferencesStore.Language
    let onOpen: (ExplorePathModuleId) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(ExplorePathL10n.string(ExplorePathKeys.pathTitle, language: language))
                .font(NorthStarType.display(22))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("explorePath.title")

            Text(ExplorePathL10n.string(ExplorePathKeys.pathSubtitle, language: language))
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)

            if let suggested = rows.first(where: { $0.state == .suggested }) {
                Text(ExplorePathL10n.string(ExplorePathKeys.todayStep, language: language))
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.9))
                    .tracking(2)
                    .accessibilityIdentifier("explorePath.todayStep")
                pathButton(for: suggested, emphasized: true)
            }

            ForEach(rows.filter { $0.state != .suggested }) { row in
                pathButton(for: row, emphasized: false)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .stroke(Color.northStarGold.opacity(0.3), lineWidth: 1)
        )
        .accessibilityIdentifier("explorePath.card")
    }

    @ViewBuilder
    private func pathButton(for row: ExplorePathRow, emphasized: Bool) -> some View {
        let locked = row.state == .locked
        Button {
            guard !locked else { return }
            onOpen(row.id)
        } label: {
            HStack(alignment: .center, spacing: 10) {
                Text(rowTitle(row))
                    .font(emphasized ? NorthStarType.body(17) : NorthStarType.body(15))
                    .foregroundStyle(
                        locked
                            ? Color.northStarParchment.opacity(0.35)
                            : Color.northStarParchment.opacity(emphasized ? 0.95 : 0.8)
                    )
                Spacer(minLength: 8)
                Text(stateLabel(row.state))
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(stateColor(row.state))
            }
            .padding(.vertical, emphasized ? 10 : 6)
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .accessibilityIdentifier("explorePath.row.\(row.id.rawValue)")
        .accessibilityLabel(rowTitle(row))
    }

    private func rowTitle(_ row: ExplorePathRow) -> String {
        language == .en ? row.titleEn : row.titleZh
    }

    private func stateLabel(_ state: ExplorePathRowState) -> String {
        switch state {
        case .suggested:
            return ExplorePathL10n.string(ExplorePathKeys.sessionHint, language: language)
        case .available:
            return ExplorePathL10n.string(ExplorePathKeys.reRead, language: language)
        case .completed:
            return ExplorePathL10n.string(ExplorePathKeys.doneState, language: language)
        case .locked:
            return ExplorePathL10n.string(ExplorePathKeys.lockedHint, language: language)
        }
    }

    private func stateColor(_ state: ExplorePathRowState) -> Color {
        switch state {
        case .suggested: return Color.northStarGold
        case .available: return Color.northStarParchment.opacity(0.45)
        case .completed: return Color.northStarParchment.opacity(0.4)
        case .locked: return Color.northStarParchment.opacity(0.3)
        }
    }
}
