import SwiftUI

/// Calm post-value soft invite to Sign in with Apple (NS-109).
///
/// Composition: benefit headline + short sentence + privacy line +
/// 「使用 Apple 登入」 / 「稍後」. Never a paywall, never an OS notification dialog.
struct AuthSoftAskSheet: View {
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    let isSigningIn: Bool
    let onAccept: () -> Void
    let onLater: () -> Void

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            VStack(alignment: .leading, spacing: 0) {
                Text(copy.headline)
                    .font(NorthStarType.display(26, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("authSoft.headline")
                    .accessibilityAddTraits(.isHeader)

                Text(copy.body)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .accessibilityIdentifier("authSoft.body")

                Text(copy.privacy)
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.4))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
                    .accessibilityIdentifier("authSoft.privacy")

                Spacer(minLength: 24)

                Button(action: onAccept) {
                    Text(isSigningIn ? (language == .en ? "Signing in…" : "登入中…") : copy.primaryCTA)
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .disabled(isSigningIn)
                .accessibilityIdentifier("authSoft.primaryCTA")
                .accessibilityLabel(AuthSoftAskCopy.primaryCTAEn)

                Button(action: onLater) {
                    Text(copy.secondaryCTA)
                        .font(NorthStarType.body(15, weight: .medium))
                        .foregroundStyle(Color.northStarParchment.opacity(0.75))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .disabled(isSigningIn)
                .padding(.top, 8)
                .accessibilityIdentifier("authSoft.secondaryCTA")
                .accessibilityLabel(AuthSoftAskCopy.secondaryCTAEn)
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        .accessibilityIdentifier("authSoft.sheet")
        .transaction { txn in
            if reduceMotion { txn.animation = nil }
        }
    }

    private var copy: AuthSoftAskCopy.Resolved {
        AuthSoftAskCopy.resolve(language: language)
    }
}
