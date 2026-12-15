import SwiftUI

/// Settings → 晨間儀式 clear control for pending 「昨夜所念」 (NS-140).
///
/// Clearing removes the morning line immediately. Does not touch push schedules.
struct MorningSeedEditor: View {
    let language: AppPreferencesStore.Language
    @Binding var pendingPreview: String?
    let onClear: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(language == .en
                 ? MorningSeed.Copy.settingsSubtitleEn
                 : MorningSeed.Copy.settingsSubtitleZh)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.75))
                .accessibilityIdentifier("morningSeed.settings.subtitle")

            if let pendingPreview, !pendingPreview.isEmpty {
                Text(pendingPreview)
                    .font(NorthStarType.body(14, weight: .medium))
                    .foregroundStyle(Color.northStarParchment.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("morningSeed.settings.preview")

                Button(action: onClear) {
                    Text(language == .en
                         ? MorningSeed.Copy.clearEn
                         : MorningSeed.Copy.clearZh)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarParchment.opacity(0.7))
                }
                .accessibilityIdentifier("morningSeed.settings.clear")
            } else {
                Text(language == .en
                     ? MorningSeed.Copy.unsetHintEn
                     : MorningSeed.Copy.unsetHintZh)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    .accessibilityIdentifier("morningSeed.settings.unset")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("morningSeed.settings")
    }
}
