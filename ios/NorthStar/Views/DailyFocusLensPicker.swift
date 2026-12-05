import SwiftUI

/// Compact 「今天我關心」 domain chips for Daily (NS-130).
///
/// Lives **near** the NS-88 weather strip (below the NS-99 skim fold). Never
/// blocks first paint of 「今日一句」. Free tier always usable — selecting a
/// domain only re-emphasizes that meter; it does not rewrite the lead headline.
struct DailyFocusLensPicker: View {
    let domains: [(id: String, titleZh: String)]
    let selectedDomainID: String
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    let onShown: (_ domainID: String) -> Void
    let onChanged: (_ domainID: String) -> Void

    @State private var shownFired = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .tracking(1.6)
                .accessibilityIdentifier("dailyFocusLens.title")

            HStack(spacing: 8) {
                ForEach(domains, id: \.id) { domain in
                    chip(domain)
                }
            }

            Text(freeNote)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .accessibilityIdentifier("dailyFocusLens.freeNote")
                .accessibilityHidden(true)
        }
        .onAppear {
            guard !shownFired else { return }
            shownFired = true
            onShown(selectedDomainID)
        }
        .accessibilityIdentifier("dailyFocusLens.picker")
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private var title: String {
        language == .en
            ? DailyFocusLens.SoftCopy.titleEn
            : DailyFocusLens.SoftCopy.titleZh
    }

    private var freeNote: String {
        language == .en
            ? DailyFocusLens.SoftCopy.freeNoteEn
            : DailyFocusLens.SoftCopy.freeNoteZh
    }

    @ViewBuilder
    private func chip(_ domain: (id: String, titleZh: String)) -> some View {
        let isSelected = domain.id == selectedDomainID
        Button {
            guard domain.id != selectedDomainID else { return }
            onChanged(domain.id)
        } label: {
            Text(domain.titleZh)
                .font(
                    isSelected
                        ? NorthStarType.body(14, weight: .medium)
                        : NorthStarType.caption(13)
                )
                .foregroundStyle(
                    Color.northStarParchment.opacity(isSelected ? 1 : 0.55)
                )
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(
                            isSelected
                                ? Color.northStarGold.opacity(0.85)
                                : Color.northStarParchment.opacity(0.22),
                            lineWidth: isSelected ? 1.5 : 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("dailyFocusLens.chip.\(domain.id)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityLabel(domain.titleZh)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: isSelected)
    }
}
