import SwiftUI

/// Offline searchable city list for birth place (NS-137) — primary input; no GPS required.
struct CitySearchField: View {
    @Binding var query: String
    @Binding var selected: BirthCity
    var placePrecision: BirthPlacePrecisionKind
    var onSelect: (BirthCity) -> Void

    private var filtered: [BirthCity] {
        BirthCity.search(query)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField(
                "",
                text: $query,
                prompt: Text(OnboardingCityWhy.searchPromptZh)
                    .foregroundStyle(Color.northStarParchment.opacity(0.35))
            )
            .font(NorthStarType.body(17))
            .foregroundStyle(Color.northStarParchment)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityIdentifier("onboarding.city.search")
            .accessibilityLabel(OnboardingCityWhy.searchPromptZh)
            .padding(.bottom, 6)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Color.northStarGold.opacity(0.35)).frame(height: 1)
            }

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(filtered) { item in
                        Button {
                            onSelect(item)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.nameZh)
                                        .font(NorthStarType.body(17, weight: .medium))
                                        .foregroundStyle(Color.northStarParchment)
                                    Text(
                                        String(
                                            format: "%@ · %.4f, %.4f",
                                            item.nameEn,
                                            item.latitude,
                                            item.longitude
                                        )
                                    )
                                    .font(NorthStarType.caption(11))
                                    .foregroundStyle(Color.northStarGold.opacity(0.7))
                                }
                                Spacer()
                                if selected.id == item.id, placePrecision != .unknown {
                                    Circle()
                                        .fill(Color.northStarCinnabar)
                                        .frame(width: 8, height: 8)
                                        .accessibilityHidden(true)
                                }
                            }
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                        }
                        .accessibilityIdentifier("onboarding.city.row.\(item.id)")
                        .accessibilityLabel("\(item.nameZh), \(item.nameEn)")
                        Rectangle()
                            .fill(Color.northStarParchment.opacity(0.08))
                            .frame(height: 1)
                    }
                    if filtered.isEmpty {
                        Text(OnboardingCityWhy.emptyResultsZh)
                            .font(NorthStarType.caption(13))
                            .foregroundStyle(Color.northStarParchment.opacity(0.5))
                            .padding(.vertical, 20)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .frame(maxHeight: 260)
        }
    }
}
