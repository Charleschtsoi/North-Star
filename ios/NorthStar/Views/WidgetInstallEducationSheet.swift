import SwiftUI

/// One-time calm invitation to place 北辰 on Home / Lock Screen (NS-96).
///
/// Composition: 日主·命宮 identity + headline + ≤2 install steps + teaser depth
/// promise. Primary 「我知道了」 / secondary 「稍後」. Ambient glance only —
/// never fear FOMO, red badges, or Live Activities.
struct WidgetInstallEducationSheet: View {
    let identityLine: String?
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    let onDone: () -> Void
    let onLater: () -> Void

    var body: some View {
        ZStack {
            InkWashBackground()
            VStack(alignment: .leading, spacing: 0) {
                if let identityLine, !identityLine.isEmpty {
                    Text(identityLine)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.9))
                        .tracking(1.1)
                        .accessibilityIdentifier("widgetEdu.identity")
                }

                Text(copy.headline)
                    .font(NorthStarType.display(26, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .padding(.top, identityLine == nil || identityLine?.isEmpty == true ? 0 : 10)
                    .accessibilityIdentifier("widgetEdu.headline")
                    .accessibilityAddTraits(.isHeader)

                Text(copy.teaser)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .accessibilityIdentifier("widgetEdu.teaser")

                VStack(alignment: .leading, spacing: 10) {
                    stepRow(number: "1", text: copy.step1, id: "widgetEdu.step1")
                    stepRow(number: "2", text: copy.step2, id: "widgetEdu.step2")
                }
                .padding(.top, 24)

                Spacer(minLength: 24)

                Button(action: onDone) {
                    Text(copy.primaryCTA)
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .accessibilityIdentifier("widgetEdu.primaryCTA")
                .accessibilityLabel(WidgetInstallEducationCopy.primaryCTAEn)

                Button(action: onLater) {
                    Text(copy.secondaryCTA)
                        .font(NorthStarType.body(15, weight: .medium))
                        .foregroundStyle(Color.northStarParchment.opacity(0.75))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .padding(.top, 8)
                .accessibilityIdentifier("widgetEdu.secondaryCTA")
                .accessibilityLabel(WidgetInstallEducationCopy.secondaryCTAEn)
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        .accessibilityIdentifier("widgetEdu.sheet")
        .transaction { txn in
            if reduceMotion { txn.animation = nil }
        }
    }

    private var copy: WidgetInstallEducationCopy.Resolved {
        WidgetInstallEducationCopy.resolve(language: language)
    }

    private func stepRow(number: String, text: String, id: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(NorthStarType.caption(12, weight: .semibold))
                .foregroundStyle(Color.northStarGold)
                .frame(width: 18, alignment: .leading)
                .accessibilityHidden(true)
            Text(text)
                .font(NorthStarType.body(14))
                .foregroundStyle(Color.northStarParchment.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }
}
