import SwiftUI

/// Settings → 晨間儀式 toggle for 「醒神漸顯」 (NS-141).
///
/// Default ON. OFF → Daily always uses the full layout (no Stage A gate).
struct MorningRevealSettingsToggle: View {
    let language: AppPreferencesStore.Language
    @Binding var isOn: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: $isOn) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(MorningRevealCoordinator.Copy.settingsToggle(language: language))
                        .font(NorthStarType.body(15, weight: .medium))
                        .foregroundStyle(Color.northStarParchment)
                    Text(MorningRevealCoordinator.Copy.settingsHint(language: language))
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Color.northStarGold)
            .accessibilityIdentifier("morningReveal.settings.toggle")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("morningReveal.settings")
    }
}
