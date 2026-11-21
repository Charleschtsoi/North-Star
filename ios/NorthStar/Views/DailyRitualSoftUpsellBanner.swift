import SwiftUI

/// NS-116 — optional dismissible soft upsell after 「今日已讀」.
///
/// Benefit-forward banner (not a blocking StoreKit sheet). Never fear FOMO /
/// “今日運勢將過期”. Primary CTA may open SoftPaywall; dismiss seals today.
struct DailyRitualSoftUpsellBanner: View {
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    let onExplorePremium: () -> Void
    let onDismiss: () -> Void

    private var copy: DailyRitualSoftUpsellCopy.Resolved {
        DailyRitualSoftUpsellCopy.resolve(language: language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(copy.headline)
                .font(NorthStarType.display(20, weight: .medium))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("dailyRitual.softUpsell.headline")

            Text(copy.body)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.78))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("dailyRitual.softUpsell.body")

            HStack(spacing: 16) {
                Button(action: onExplorePremium) {
                    Text(copy.primaryCTA)
                        .font(NorthStarType.body(15, weight: .medium))
                        .foregroundStyle(Color.northStarInk)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.northStarGold)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("dailyRitual.softUpsell.primary")
                .accessibilityLabel(
                    language == .en
                        ? DailyRitualSoftUpsellCopy.primaryCTAEn
                        : DailyRitualSoftUpsellCopy.primaryCTAZh
                )

                Button(action: onDismiss) {
                    Text(copy.dismissCTA)
                        .font(NorthStarType.body(15))
                        .foregroundStyle(Color.northStarGold.opacity(0.85))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("dailyRitual.softUpsell.dismiss")
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            Rectangle()
                .stroke(Color.northStarGold.opacity(0.35), lineWidth: 1)
        )
        .accessibilityIdentifier("dailyRitual.softUpsell.banner")
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: true)
    }
}
