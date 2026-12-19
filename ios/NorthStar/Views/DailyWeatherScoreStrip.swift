import SwiftUI

/// Daily 「今日氣象」 strip — ink/gold weather bands, not casino meters (NS-88).
///
/// - Focus domain emphasized; others quieter
/// - No red-flash danger, glow effects, or spinning page-pager motion
/// - Tap → one why-line (日主 × 流日); focus never paywalled
struct DailyWeatherScoreStrip: View {
    let meters: [DailyWeatherMeter]
    let language: AppPreferencesStore.Language
    let onFocusView: () -> Void
    let onTap: (_ meter: DailyWeatherMeter) -> Void
    /// NS-116 — user-initiated Premium depth (locked meter); never auto mid-ritual.
    var onPremiumDepthTap: ((_ meter: DailyWeatherMeter) -> Void)? = nil
    /// NS-144 — mute low-band chrome on hard days (never red-alert / strobe).
    var isHardDay: Bool = false

    @State private var selected: DailyWeatherMeter?
    @State private var didTrackFocus = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(sectionTitle)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.85))
                .tracking(2)
                .accessibilityIdentifier("dailyWeather.sectionTitle")

            VStack(spacing: 10) {
                ForEach(meters) { meter in
                    meterRow(meter)
                }
            }
        }
        .onAppear {
            guard !didTrackFocus else { return }
            didTrackFocus = true
            onFocusView()
        }
        .sheet(item: $selected) { meter in
            whySheet(meter)
                .presentationDetents([.fraction(0.32), .medium])
                .presentationDragIndicator(.visible)
        }
        .accessibilityIdentifier("dailyWeather.strip")
    }

    private var sectionTitle: String {
        language == .en
            ? DailyWeatherScoreCopyBank.sectionTitleEn
            : DailyWeatherScoreCopyBank.sectionTitleZh
    }

    @ViewBuilder
    private func meterRow(_ meter: DailyWeatherMeter) -> some View {
        Button {
            if meter.isReadable {
                onTap(meter)
                selected = meter
            } else {
                // NS-116 — Premium-labeled depth only; never auto mid-ritual.
                onPremiumDepthTap?(meter)
            }
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(meter.titleZh)
                            .font(
                                meter.isFocus
                                    ? NorthStarType.display(18, weight: .medium)
                                    : NorthStarType.body(15)
                            )
                            .foregroundStyle(
                                Color.northStarParchment.opacity(meter.isFocus ? 1 : 0.55)
                            )

                        if meter.isFocus {
                            Text(language == .en ? "Focus" : "焦點")
                                .font(NorthStarType.caption(10))
                                .foregroundStyle(Color.northStarGold)
                                .tracking(1)
                                .accessibilityHidden(true)
                        }

                        if !meter.isReadable {
                            Text(
                                language == .en
                                    ? DailyRitualSoftUpsellCopy.premiumDepthLabelEn
                                    : DailyRitualSoftUpsellCopy.premiumDepthLabelZh
                            )
                            .font(NorthStarType.caption(10))
                            .foregroundStyle(Color.northStarGold.opacity(0.7))
                            .tracking(1)
                            .accessibilityIdentifier("dailyWeather.meter.premiumLabel.\(meter.id)")
                        }
                    }

                    if meter.isReadable {
                        // Quiet ink track + gold fill — never cinnabar "danger" for low bands.
                        // NS-144 hard days further mute ease/rest chrome (no strobe / countdown).
                        let barGold = HardDaySignal.lowBands.contains(meter.band) && isHardDay
                            ? (meter.isFocus ? 0.32 : 0.16)
                            : (meter.isFocus ? 0.55 : 0.28)
                        let labelOpacity = HardDaySignal.meterOpacity(
                            for: meter.band,
                            isHardDay: isHardDay,
                            isFocus: meter.isFocus
                        ) * (meter.isFocus ? 0.75 : 0.5)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.northStarParchment.opacity(0.08))
                                Capsule()
                                    .fill(Color.northStarGold.opacity(barGold))
                                    .frame(width: max(8, geo.size.width * meter.band.barFill))
                            }
                        }
                        .frame(height: 4)
                        .accessibilityHidden(true)

                        Text(meter.band.labelZh)
                            .font(NorthStarType.caption(11))
                            .foregroundStyle(
                                Color.northStarParchment.opacity(labelOpacity)
                            )
                    } else {
                        // Soft Premium hint — calm unlock line, never fear teaser.
                        Text(
                            language == .en
                                ? DailyWeatherScoreCopyBank.premiumSoftHintEn
                                : DailyWeatherScoreCopyBank.premiumSoftHintZh
                        )
                        .font(NorthStarType.caption(11))
                        .foregroundStyle(Color.northStarGold.opacity(0.45))
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, meter.isFocus ? 12 : 8)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 0)
                    .fill(Color.northStarParchment.opacity(meter.isFocus ? 0.04 : 0))
            )
            .overlay(
                Rectangle()
                    .stroke(
                        Color.northStarGold.opacity(meter.isFocus ? 0.35 : 0.12),
                        lineWidth: 1
                    )
            )
            .opacity(meter.isFocus || meter.isReadable ? 1 : 0.72)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("dailyWeather.meter.\(meter.id)")
        .accessibilityLabel(
            language == .en ? meter.accessibilityLabelEn : meter.accessibilityLabelZh
        )
        .accessibilityHint(
            meter.isReadable
                ? (language == .en ? "Shows one short why line" : "顯示一句為什麼")
                : (language == .en
                    ? DailyWeatherScoreCopyBank.premiumSoftHintEn
                    : DailyWeatherScoreCopyBank.premiumSoftHintZh)
        )
        .accessibilityAddTraits(meter.isFocus ? [.isSelected] : [])
    }

    private func whySheet(_ meter: DailyWeatherMeter) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(
                language == .en
                    ? DailyWeatherScoreCopyBank.whySheetTitleEn
                    : DailyWeatherScoreCopyBank.whySheetTitleZh
            )
            .font(NorthStarType.caption(12))
            .foregroundStyle(Color.northStarGold.opacity(0.85))
            .tracking(2)

            Text("\(meter.titleZh) · \(meter.band.labelZh)")
                .font(NorthStarType.display(22, weight: .medium))
                .foregroundStyle(Color.northStarParchment)

            Text(meter.whyLine)
                .font(NorthStarType.body(16))
                .foregroundStyle(Color.northStarParchment.opacity(0.88))
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("dailyWeather.whyLine")

            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.northStarInk)
        .accessibilityIdentifier("dailyWeather.whySheet")
    }
}
