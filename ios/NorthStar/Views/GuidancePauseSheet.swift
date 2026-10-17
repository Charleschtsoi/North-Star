import SwiftUI

/// Compact Profile sheet for intentional Pause (NS-70).
///
/// Single calm surface: preset durations, optional custom end date, or early resume.
struct GuidancePauseSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var preferences: AppPreferencesStore

    let isPaused: Bool
    let statusLabel: String?
    let onStartDays: (Int) -> Void
    let onStartCustom: (Date) -> Void
    let onResumeEarly: () -> Void

    @State private var customEnd = Calendar.current.date(
        byAdding: .day,
        value: 5,
        to: .now
    ) ?? .now.addingTimeInterval(5 * 86_400)

    private var language: AppPreferencesStore.Language { preferences.language }

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground(accent: .northStarGold)
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text(GuidancePauseSettings.string(GuidancePauseSettings.KeysL10n.title, language: language))
                            .font(NorthStarType.title(22))
                            .foregroundStyle(Color.northStarParchment)
                            .accessibilityIdentifier("pause.title")

                        Text(GuidancePauseSettings.string(GuidancePauseSettings.KeysL10n.subtitle, language: language))
                            .font(NorthStarType.body(15))
                            .foregroundStyle(Color.northStarGold.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)

                        if isPaused, let statusLabel {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(statusLabel)
                                    .font(NorthStarType.body(16, weight: .medium))
                                    .foregroundStyle(Color.northStarParchment)
                                    .accessibilityIdentifier("pause.status")

                                Button {
                                    onResumeEarly()
                                    dismiss()
                                } label: {
                                    Text(GuidancePauseSettings.string(
                                        GuidancePauseSettings.KeysL10n.earlyResume,
                                        language: language
                                    ))
                                    .font(NorthStarType.body(16, weight: .medium))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                }
                                .buttonStyle(NorthStarPrimaryButtonStyle())
                                .accessibilityIdentifier("pause.earlyResume")
                            }
                        } else {
                            VStack(spacing: 10) {
                                ForEach(GuidancePauseSettings.presetDays, id: \.self) { days in
                                    Button {
                                        onStartDays(days)
                                        dismiss()
                                    } label: {
                                        Text(presetLabel(days))
                                            .font(NorthStarType.body(16, weight: .medium))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 14)
                                    }
                                    .buttonStyle(NorthStarSecondaryButtonStyle())
                                    .accessibilityIdentifier("pause.days.\(days)")
                                }
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text(GuidancePauseSettings.string(
                                    GuidancePauseSettings.KeysL10n.customEnd,
                                    language: language
                                ))
                                .font(NorthStarType.body(15, weight: .medium))
                                .foregroundStyle(Color.northStarParchment)

                                DatePicker(
                                    "",
                                    selection: $customEnd,
                                    in: Date()...,
                                    displayedComponents: .date
                                )
                                .labelsHidden()
                                .tint(Color.northStarCinnabar)
                                .accessibilityIdentifier("pause.customDate")

                                Button {
                                    onStartCustom(customEnd)
                                    dismiss()
                                } label: {
                                    Text(language == .en ? "Pause until this date" : "暫停至這一天")
                                        .font(NorthStarType.body(16, weight: .medium))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                }
                                .buttonStyle(NorthStarPrimaryButtonStyle())
                                .accessibilityIdentifier("pause.customConfirm")
                            }
                        }
                    }
                    .padding(24)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language == .en ? "Close" : "關閉") { dismiss() }
                        .foregroundStyle(Color.northStarGold)
                }
            }
        }
    }

    private func presetLabel(_ days: Int) -> String {
        switch days {
        case 3: return GuidancePauseSettings.string(GuidancePauseSettings.KeysL10n.days3, language: language)
        case 7: return GuidancePauseSettings.string(GuidancePauseSettings.KeysL10n.days7, language: language)
        case 14: return GuidancePauseSettings.string(GuidancePauseSettings.KeysL10n.days14, language: language)
        default: return "\(days)"
        }
    }
}

#if DEBUG
#Preview {
    GuidancePauseSheet(
        isPaused: false,
        statusLabel: nil,
        onStartDays: { _ in },
        onStartCustom: { _ in },
        onResumeEarly: {}
    )
    .environmentObject(AppPreferencesStore())
}
#endif
