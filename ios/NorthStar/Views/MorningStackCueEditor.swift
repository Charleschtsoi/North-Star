import SwiftUI

/// Settings → 晨間儀式 editor for optional cue stack (NS-126).
///
/// Edit / clear the Home 「接在…之後」 line. Clearing removes the line immediately.
/// Does not touch push schedules (NS-87 remains independent).
struct MorningStackCueEditor: View {
    let language: AppPreferencesStore.Language
    @Binding var cue: String?
    let onSet: (String) -> Void
    let onClear: () -> Void

    @State private var customText: String = ""
    @State private var selectedPreset: MorningStackCuePreset?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(language == .en
                 ? MorningStackCue.Copy.settingsSubtitleEn
                 : MorningStackCue.Copy.settingsSubtitleZh)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.75))
                .accessibilityIdentifier("morningCue.settings.subtitle")

            if let cue, let line = MorningStackCue.homeLine(cue: cue, language: language) {
                Text(line)
                    .font(NorthStarType.body(15, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("morningCue.settings.preview")
            } else {
                Text(language == .en
                     ? MorningStackCue.Copy.unsetHintEn
                     : MorningStackCue.Copy.unsetHintZh)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    .accessibilityIdentifier("morningCue.settings.unset")
            }

            MorningStackCueChipRow(
                language: language,
                selectedPreset: selectedPreset,
                onSelect: { preset in
                    selectedPreset = preset
                    customText = ""
                    onSet(preset.stem)
                    cue = preset.stem
                }
            )
            .accessibilityIdentifier("morningCue.settings.chips")

            HStack(spacing: 8) {
                TextField(
                    language == .en
                        ? MorningStackCue.Copy.freeTextPlaceholderEn
                        : MorningStackCue.Copy.freeTextPlaceholderZh,
                    text: $customText
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(NorthStarType.body(14))
                .foregroundStyle(Color.northStarParchment)
                .onChange(of: customText) { _, value in
                    if value.count > MorningStackCue.maxFreeTextLength {
                        customText = String(value.prefix(MorningStackCue.maxFreeTextLength))
                    }
                }
                .accessibilityIdentifier("morningCue.settings.freeText")

                Button {
                    guard let normalized = MorningStackCue.normalize(customText) else { return }
                    selectedPreset = nil
                    onSet(normalized)
                    cue = normalized
                } label: {
                    Text(language == .en
                         ? MorningStackCue.Copy.saveEn
                         : MorningStackCue.Copy.saveZh)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold)
                }
                .disabled(MorningStackCue.normalize(customText) == nil)
                .accessibilityIdentifier("morningCue.settings.saveCustom")
            }

            if cue != nil {
                Button {
                    selectedPreset = nil
                    customText = ""
                    onClear()
                    cue = nil
                } label: {
                    Text(language == .en
                         ? MorningStackCue.Copy.clearEn
                         : MorningStackCue.Copy.clearZh)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarParchment.opacity(0.7))
                }
                .accessibilityIdentifier("morningCue.settings.clear")
            }
        }
        .onAppear {
            if let cue, let preset = MorningStackCuePreset.matching(stem: cue) {
                selectedPreset = preset
            } else if let cue {
                customText = cue
            }
        }
    }
}
