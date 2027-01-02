import SwiftUI

/// Compact 「已收到」 surface for same-day re-open after 「今日已讀」 (NS-98).
///
/// Composition: optional 日主·命宮 identity + today’s one-line takeaway + soft
/// agency copy + single primary 「展開今日」. No streak, finish-guilt, badges,
/// or paywall on this path.
struct SameDayReopenGlanceView: View {
    let identityLine: String?
    let takeaway: String
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    let onExpand: () -> Void
    /// NS-112 — optional “today’s chosen line” when a micro-intent was picked.
    var chosenMicroIntentLine: String? = nil
    /// NS-145 — optional private kept 「今日一句」 crumb (same-day calm glance).
    var keptDailyLine: String? = nil
    var onKeptLineAppeared: (() -> Void)? = nil
    /// NS-158 — optional soft 「今日落實」 carry crumb (same-day calm glance).
    var carriedPhrase: String? = nil
    var onCarryAppeared: (() -> Void)? = nil
    var onClearCarry: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(copy.title)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .tracking(2.0)
                .accessibilityIdentifier("sameDayGlance.title")
                .accessibilityAddTraits(.isHeader)

            if let identityLine, !identityLine.isEmpty {
                Text(identityLine)
                    .font(NorthStarType.display(22, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .padding(.top, 14)
                    .accessibilityIdentifier("sameDayGlance.identity")
            }

            if !takeaway.isEmpty {
                Text(takeaway)
                    .font(NorthStarType.body(17, weight: .medium))
                    .foregroundStyle(Color.northStarParchment.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, identityLine == nil || identityLine?.isEmpty == true ? 14 : 12)
                    .accessibilityIdentifier("sameDayGlance.takeaway")
            }

            if let keptDailyLine, !keptDailyLine.isEmpty {
                DailyLineBookmarkCrumb(
                    line: keptDailyLine,
                    language: language,
                    onAppearReshown: { onKeptLineAppeared?() }
                )
                .padding(.top, 12)
                .accessibilityIdentifier("sameDayGlance.keptLine")
            }

            if let carriedPhrase, !carriedPhrase.isEmpty {
                DailyCarryCrumb(
                    phrase: carriedPhrase,
                    language: language,
                    onClear: onClearCarry,
                    onAppearGlance: { onCarryAppeared?() }
                )
                .padding(.top, 12)
                .accessibilityIdentifier("sameDayGlance.dailyCarry")
            }

            if let chosenMicroIntentLine, !chosenMicroIntentLine.isEmpty {
                Text(chosenMicroIntentLine)
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .accessibilityIdentifier("sameDayGlance.microIntent")
            }

            Text(copy.soft)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
                .accessibilityIdentifier("sameDayGlance.soft")

            Spacer(minLength: 36)

            Button(action: onExpand) {
                Text(copy.expandCTA)
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .accessibilityIdentifier("sameDayGlance.expandCTA")
            .accessibilityLabel(SameDayReopenGlanceCopy.expandEn)
        }
        .padding(.horizontal, 22)
        .padding(.top, 28)
        .padding(.bottom, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityIdentifier("sameDayGlance.surface")
        .transaction { txn in
            if reduceMotion { txn.animation = nil }
        }
    }

    private var copy: SameDayReopenGlanceCopy.Resolved {
        SameDayReopenGlanceCopy.resolve(language: language)
    }
}
