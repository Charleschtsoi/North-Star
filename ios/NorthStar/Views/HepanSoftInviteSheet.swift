import SwiftUI

/// Calm post-value soft invite to try 合盤 (NS-104).
///
/// Composition: one headline + one short sentence + 「邀請」 / 「稍後」.
/// Never requests Contacts permission; never ranks or fear-gates the user.
struct HepanSoftInviteSheet: View {
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    let onAccept: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            VStack(alignment: .leading, spacing: 0) {
                Text(copy.headline)
                    .font(NorthStarType.display(26, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("hepanSoft.headline")
                    .accessibilityAddTraits(.isHeader)

                Text(copy.body)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .accessibilityIdentifier("hepanSoft.body")

                Spacer(minLength: 24)

                Button(action: onAccept) {
                    Text(copy.primaryCTA)
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .accessibilityIdentifier("hepanSoft.primaryCTA")
                .accessibilityLabel(HepanSoftInviteCopy.primaryCTAEn)

                Button(action: onDismiss) {
                    Text(copy.secondaryCTA)
                        .font(NorthStarType.body(15, weight: .medium))
                        .foregroundStyle(Color.northStarParchment.opacity(0.75))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .padding(.top, 8)
                .accessibilityIdentifier("hepanSoft.secondaryCTA")
                .accessibilityLabel(HepanSoftInviteCopy.secondaryCTAEn)
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        .accessibilityIdentifier("hepanSoft.sheet")
        .transaction { txn in
            if reduceMotion { txn.animation = nil }
        }
    }

    private var copy: HepanSoftInviteCopy.Resolved {
        HepanSoftInviteCopy.resolve(language: language)
    }
}
