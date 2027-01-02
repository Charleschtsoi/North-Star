import SwiftUI

/// Compact 「落實」 / 「今日落實」+「先不帶」 chip for one 「可選」 row (NS-158).
///
/// Invitation-only — never a checkbox streak. 緩一緩 rows never host this control.
struct DailyCarryChip: View {
    let isCarried: Bool
    let language: AppPreferencesStore.Language
    let onApply: () -> Void
    let onClear: () -> Void

    var body: some View {
        if isCarried {
            HStack(spacing: 8) {
                Text(DailyCarry.appliedLabel(language: language))
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarGold.opacity(0.95))
                    .tracking(1.2)
                    .accessibilityIdentifier("dailyCarry.applied")

                Button(action: onClear) {
                    Text(DailyCarry.clearLabel(language: language))
                        .font(NorthStarType.caption(11))
                        .foregroundStyle(Color.northStarParchment.opacity(0.55))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("dailyCarry.clear")
                .accessibilityLabel(DailyCarry.clearLabel(language: language))
                .accessibilityHint(
                    language == .en
                        ? DailyCarry.Copy.a11yClearHintEn
                        : DailyCarry.Copy.a11yClearHintZh
                )
            }
        } else {
            Button(action: onApply) {
                Text(DailyCarry.applyLabel(language: language))
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarGold.opacity(0.88))
                    .tracking(1.2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .overlay(
                        Rectangle()
                            .stroke(Color.northStarGold.opacity(0.35), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("dailyCarry.apply")
            .accessibilityLabel(DailyCarry.applyLabel(language: language))
            .accessibilityHint(
                language == .en
                    ? DailyCarry.Copy.a11yApplyHintEn
                    : DailyCarry.Copy.a11yApplyHintZh
            )
        }
    }
}

/// Quiet mid-day / NS-98 glance crumb for 「今日落實」 (NS-158).
struct DailyCarryCrumb: View {
    let phrase: String
    let language: AppPreferencesStore.Language
    var onClear: (() -> Void)? = nil
    let onAppearGlance: () -> Void

    @State private var didTrack = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(DailyCarry.glanceLabel(language: language))
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                    .tracking(2)
                    .accessibilityIdentifier("dailyCarry.crumb.label")

                Spacer(minLength: 0)

                if let onClear {
                    Button(action: onClear) {
                        Text(DailyCarry.clearLabel(language: language))
                            .font(NorthStarType.caption(11))
                            .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("dailyCarry.crumb.clear")
                }
            }

            Text(DailyCarry.inviteLabel(language: language))
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarParchment.opacity(0.55))
                .accessibilityIdentifier("dailyCarry.crumb.invite")

            Text(phrase)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.88))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("dailyCarry.crumb.phrase")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .accessibilityIdentifier("dailyCarry.crumb")
        .onAppear {
            guard !didTrack else { return }
            didTrack = true
            onAppearGlance()
        }
    }
}
