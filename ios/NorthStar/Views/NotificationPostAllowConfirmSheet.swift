import SwiftUI

/// NS-156 — calm post-Allow 「就這樣提醒你」 expectation confirm.
///
/// Finite 水墨 sheet after OS authorization = granted. Primary 「知道了」,
/// secondary 「調整提醒」 → Profile 通知 prefs, optional 「先不要」 turns morning
/// guidance category off without guilt (OS permission stays).
struct NotificationPostAllowConfirmSheet: View {
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    let windowLabelZh: String
    let onGotIt: () -> Void
    let onOpenPrefs: () -> Void
    let onDisableGuidance: () -> Void

    var body: some View {
        ZStack {
            InkWashBackground()
            VStack(alignment: .leading, spacing: 0) {
                Text(copy.title)
                    .font(NorthStarType.display(26, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("postAllow.title")
                    .accessibilityAddTraits(.isHeader)

                Text(copy.body)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
                    .accessibilityIdentifier("postAllow.body")

                Spacer(minLength: 28)

                Button(action: onGotIt) {
                    Text(copy.primaryCTA)
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .accessibilityIdentifier("postAllow.primaryCTA")
                .accessibilityLabel(copy.primaryCTAA11yEn)

                Button(action: onOpenPrefs) {
                    Text(copy.secondaryCTA)
                        .font(NorthStarType.body(15, weight: .medium))
                        .foregroundStyle(Color.northStarParchment.opacity(0.85))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .padding(.top, 8)
                .accessibilityIdentifier("postAllow.secondaryCTA")
                .accessibilityLabel(copy.secondaryCTAA11yEn)

                Button(action: onDisableGuidance) {
                    Text(copy.tertiaryCTA)
                        .font(NorthStarType.body(14))
                        .foregroundStyle(Color.northStarParchment.opacity(0.55))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .padding(.top, 4)
                .accessibilityIdentifier("postAllow.tertiaryCTA")
                .accessibilityLabel(copy.tertiaryCTAA11yEn)
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        .accessibilityIdentifier("postAllow.sheet")
        .transaction { txn in
            if reduceMotion { txn.animation = nil }
        }
    }

    private var copy: PostAllowConfirmCopy.Resolved {
        PostAllowConfirmCopy.resolve(language: language, windowLabelZh: windowLabelZh)
    }
}
