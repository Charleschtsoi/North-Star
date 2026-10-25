import SwiftUI

/// Daily 「今日可選 / 今日緩一緩」 — finite agency options, not a 黃曆 doom list (NS-89).
///
/// - Max 2 rows per column; empty column allowed
/// - Tap → one why-line (日主 × 流日); no fear amplify
/// - Free tier shows **both** columns — never lock 緩一緩 behind paywall
/// - No checkboxes / failed state; 「今日已讀」 stays independent (NS-78)
struct DailyAgencyOptionsView: View {
    let chooseItems: [DailyAgencyOptionItem]
    let easeItems: [DailyAgencyOptionItem]
    let language: AppPreferencesStore.Language
    let onTap: (_ item: DailyAgencyOptionItem) -> Void

    @State private var selected: DailyAgencyOptionItem?

    var body: some View {
        HStack(alignment: .top, spacing: 28) {
            column(
                title: language == .en
                    ? DailyAgencyOptionCopyBank.chooseColumnTitleEn
                    : DailyAgencyOptionCopyBank.chooseColumnTitleZh,
                items: chooseItems,
                titleColor: Color.northStarGold,
                accessibilityId: "dailyAgency.column.choose"
            )
            column(
                title: language == .en
                    ? DailyAgencyOptionCopyBank.easeColumnTitleEn
                    : DailyAgencyOptionCopyBank.easeColumnTitleZh,
                items: easeItems,
                // Ink/gold pacing — never cinnabar "danger" for 緩一緩.
                titleColor: Color.northStarGold.opacity(0.7),
                accessibilityId: "dailyAgency.column.ease"
            )
        }
        .sheet(item: $selected) { item in
            whySheet(item)
                .presentationDetents([.fraction(0.32), .medium])
                .presentationDragIndicator(.visible)
        }
        .accessibilityIdentifier("dailyAgency.surface")
    }

    @ViewBuilder
    private func column(
        title: String,
        items: [DailyAgencyOptionItem],
        titleColor: Color,
        accessibilityId: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(NorthStarType.caption(12))
                .foregroundStyle(titleColor)
                .tracking(2)
                .accessibilityAddTraits(.isHeader)

            if items.isEmpty {
                Text(
                    language == .en
                        ? DailyAgencyOptionCopyBank.emptyColumnHintEn
                        : DailyAgencyOptionCopyBank.emptyColumnHintZh
                )
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarParchment.opacity(0.4))
            } else {
                ForEach(items) { item in
                    Button {
                        onTap(item)
                        selected = item
                    } label: {
                        HStack(alignment: .top, spacing: 6) {
                            Text(item.phraseZh)
                                .font(NorthStarType.body(15))
                                .foregroundStyle(Color.northStarParchment.opacity(0.9))
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Color.northStarGold.opacity(0.45))
                                .padding(.top, 4)
                                .accessibilityHidden(true)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.accessibilityLabelZh)
                    .accessibilityHint(
                        language == .en
                            ? "Shows a short why line"
                            : "顯示一句為什麼"
                    )
                    .accessibilityIdentifier("dailyAgency.row.\(item.id)")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier(accessibilityId)
    }

    private func whySheet(_ item: DailyAgencyOptionItem) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(
                language == .en
                    ? DailyAgencyOptionCopyBank.whySheetTitleEn
                    : DailyAgencyOptionCopyBank.whySheetTitleZh
            )
            .font(NorthStarType.caption(12))
            .foregroundStyle(Color.northStarGold.opacity(0.85))
            .tracking(2)

            Text(item.phraseZh)
                .font(NorthStarType.display(20, weight: .medium))
                .foregroundStyle(Color.northStarParchment)

            Text(item.whyLine)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.northStarInk)
        .accessibilityIdentifier("dailyAgency.whySheet")
    }
}
