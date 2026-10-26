import SwiftUI

/// Calm empty 合盤 composition — one CTA, one agency sentence (NS-90).
///
/// Not a ranking/fear teaser. Brand-calm ink/gold surface.
struct HepanInviteEmptyState: View {
    var onInvite: () -> Void
    var language: AppPreferencesStore.Language = .zhHant

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(HepanInviteCopy.emptyCTATitleZh)
                .font(NorthStarType.display(26))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityAddTraits(.isHeader)

            Text(bodyCopy)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.75))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: onInvite) {
                Text(HepanInviteCopy.emptyCTATitleZh)
                    .font(NorthStarType.body(16, weight: .medium))
                    .foregroundStyle(Color.northStarInk)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(Color.northStarGold)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("hepan.invite.emptyCTA")
            .accessibilityLabel(HepanInviteCopy.emptyCTATitleZh)
            .accessibilityHint(bodyCopy)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("hepan.invite.emptyState")
    }

    private var bodyCopy: String {
        language == .en
            ? HepanInviteCopy.emptyCTABodyEn
            : HepanInviteCopy.emptyCTABodyZh
    }
}
