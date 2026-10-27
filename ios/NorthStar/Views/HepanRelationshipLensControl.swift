import SwiftUI

/// Segmented 合盤 relationship lens control (NS-91).
///
/// Order: 友情 (default) / 愛情 / 事業夥伴. Switching is local — no reload guilt.
struct HepanRelationshipLensControl: View {
    @Binding var selection: HepanRelationshipLens
    var language: AppPreferencesStore.Language = .zhHant
    var onSelect: ((HepanRelationshipLens) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(HepanRelationshipLensL10n.string(
                HepanRelationshipLensKeys.controlLabel,
                language: language
            ))
            .font(NorthStarType.caption(12))
            .foregroundStyle(Color.northStarGold)
            .accessibilityIdentifier("hepan.lens.label")

            HStack(spacing: 8) {
                ForEach(HepanRelationshipLens.segmentOrder) { lens in
                    Button {
                        guard selection != lens else { return }
                        selection = lens
                        onSelect?(lens)
                    } label: {
                        Text(lens.label(language: language))
                            .font(NorthStarType.body(13, weight: .medium))
                            .foregroundStyle(
                                selection == lens
                                    ? Color.northStarInk : Color.northStarParchment
                            )
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                            .background(
                                selection == lens
                                    ? Color.northStarGold : Color.northStarInkElevated
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("hepan.lens.\(lens.analyticsValue)")
                    .accessibilityLabel(lens.label(language: language))
                    .accessibilityAddTraits(selection == lens ? .isSelected : [])
                }
            }
            .accessibilityIdentifier("hepan.lens.control")
        }
    }
}
