import SwiftUI

/// One-time soft offer for optional morning cue stack (NS-126).
///
/// Presented only after ≥1 successful 「今日已讀」. 「先不用」 dismisses without
/// nag; Settings → 晨間儀式 remains the durable editor. Never schedules pushes.
struct MorningStackCueSheet: View {
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    let onSave: (String) -> Void
    let onDismiss: () -> Void

    @State private var customText: String = ""
    @State private var selectedPreset: MorningStackCuePreset?

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            VStack(alignment: .leading, spacing: 0) {
                Text(headline)
                    .font(NorthStarType.display(26, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("morningCue.sheet.headline")
                    .accessibilityAddTraits(.isHeader)

                Text(bodyCopy)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .accessibilityIdentifier("morningCue.sheet.body")

                MorningStackCueChipRow(
                    language: language,
                    selectedPreset: selectedPreset,
                    onSelect: { preset in
                        selectedPreset = preset
                        customText = ""
                    }
                )
                .padding(.top, 22)
                .accessibilityIdentifier("morningCue.sheet.chips")

                TextField(freeTextPlaceholder, text: $customText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 14)
                    .background(Color.northStarInk.opacity(0.35))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .padding(.top, 14)
                    .onChange(of: customText) { _, value in
                        if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            selectedPreset = nil
                        }
                        if value.count > MorningStackCue.maxFreeTextLength {
                            customText = String(value.prefix(MorningStackCue.maxFreeTextLength))
                        }
                    }
                    .accessibilityIdentifier("morningCue.sheet.freeText")

                Spacer(minLength: 24)

                Button(action: save) {
                    Text(saveLabel)
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .disabled(!canSave)
                .accessibilityIdentifier("morningCue.sheet.save")

                Button(action: onDismiss) {
                    Text(dismissLabel)
                        .font(NorthStarType.body(15, weight: .medium))
                        .foregroundStyle(Color.northStarParchment.opacity(0.75))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .padding(.top, 8)
                .accessibilityIdentifier("morningCue.sheet.dismiss")
                .accessibilityLabel(MorningStackCue.Copy.sheetDismissEn)
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        .accessibilityIdentifier("morningCue.sheet")
        .transaction { txn in
            if reduceMotion { txn.animation = nil }
        }
    }

    private var canSave: Bool {
        if selectedPreset != nil { return true }
        return MorningStackCue.normalize(customText) != nil
    }

    private func save() {
        if let preset = selectedPreset {
            onSave(preset.stem)
            return
        }
        if let custom = MorningStackCue.normalize(customText) {
            onSave(custom)
        }
    }

    private var headline: String {
        language == .en
            ? MorningStackCue.Copy.sheetHeadlineEn
            : MorningStackCue.Copy.sheetHeadlineZh
    }

    private var bodyCopy: String {
        language == .en
            ? MorningStackCue.Copy.sheetBodyEn
            : MorningStackCue.Copy.sheetBodyZh
    }

    private var dismissLabel: String {
        language == .en
            ? MorningStackCue.Copy.sheetDismissEn
            : MorningStackCue.Copy.sheetDismissZh
    }

    private var saveLabel: String {
        language == .en
            ? MorningStackCue.Copy.saveEn
            : MorningStackCue.Copy.saveZh
    }

    private var freeTextPlaceholder: String {
        language == .en
            ? MorningStackCue.Copy.freeTextPlaceholderEn
            : MorningStackCue.Copy.freeTextPlaceholderZh
    }
}

/// Shared preset chip row for soft sheet + Settings editor (NS-126).
struct MorningStackCueChipRow: View {
    let language: AppPreferencesStore.Language
    let selectedPreset: MorningStackCuePreset?
    let onSelect: (MorningStackCuePreset) -> Void

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 88), spacing: 8)],
            alignment: .leading,
            spacing: 8
        ) {
            ForEach(MorningStackCuePreset.allCases) { preset in
                let selected = selectedPreset == preset
                Button {
                    onSelect(preset)
                } label: {
                    Text(language == .en ? preset.chipLabelEn : preset.chipLabelZh)
                        .font(NorthStarType.caption(13))
                        .foregroundStyle(
                            selected
                                ? Color.northStarInk
                                : Color.northStarParchment.opacity(0.9)
                        )
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            selected
                                ? Color.northStarGold
                                : Color.northStarParchment.opacity(0.08)
                        )
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("morningCue.chip.\(preset.rawValue)")
            }
        }
    }
}
