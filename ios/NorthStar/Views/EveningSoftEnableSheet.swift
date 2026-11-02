import SwiftUI

/// Calm secondary invite to enable NS-66 evening wind-down (NS-97).
///
/// Composition: headline 「今晚想輕輕回顧嗎？」 + ≤1 sentence + optional hour
/// picker (19/20/21) + 「開啟今晚回顧」 / 「不用了」. Never requests OS
/// notification permission — reflective, not predictive.
struct EveningSoftEnableSheet: View {
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    let allowedHours: [Int]
    @Binding var selectedHour: Int
    let onAccept: () -> Void
    let onDecline: () -> Void

    var body: some View {
        ZStack {
            InkWashBackground()
            VStack(alignment: .leading, spacing: 0) {
                Text(copy.headline)
                    .font(NorthStarType.display(26, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("eveningSoft.headline")
                    .accessibilityAddTraits(.isHeader)

                Text(copy.body)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .accessibilityIdentifier("eveningSoft.body")

                Text(copy.timeHint)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.9))
                    .tracking(1.0)
                    .padding(.top, 24)
                    .accessibilityIdentifier("eveningSoft.timeHint")

                Picker(copy.timeHint, selection: $selectedHour) {
                    ForEach(allowedHours, id: \.self) { hour in
                        Text(String(format: "%02d:00", hour))
                            .tag(hour)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.top, 10)
                .accessibilityIdentifier("eveningSoft.hourPicker")

                Spacer(minLength: 24)

                Button(action: onAccept) {
                    Text(copy.primaryCTA)
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .accessibilityIdentifier("eveningSoft.primaryCTA")
                .accessibilityLabel(EveningSoftEnableCopy.primaryCTAEn)

                Button(action: onDecline) {
                    Text(copy.secondaryCTA)
                        .font(NorthStarType.body(15, weight: .medium))
                        .foregroundStyle(Color.northStarParchment.opacity(0.75))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .padding(.top, 8)
                .accessibilityIdentifier("eveningSoft.secondaryCTA")
                .accessibilityLabel(EveningSoftEnableCopy.secondaryCTAEn)
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        .accessibilityIdentifier("eveningSoft.sheet")
        .transaction { txn in
            if reduceMotion { txn.animation = nil }
        }
    }

    private var copy: EveningSoftEnableCopy.Resolved {
        EveningSoftEnableCopy.resolve(language: language)
    }
}
