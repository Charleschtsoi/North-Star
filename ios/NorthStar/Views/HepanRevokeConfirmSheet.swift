import SwiftUI

/// Calm 解除合盤 confirm sheet (NS-146).
///
/// Equal-weight Cancel / Confirm; effect list in plain language; optional
/// 「不再接收邀請」 off by default (never a dark pre-checked 「也封鎖」).
/// Birth date/time/place never appear.
struct HepanRevokeConfirmSheet: View {
    let friendUsername: String
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    let onCancel: () -> Void
    let onConfirm: (_ muteInvites: Bool) -> Void

    @State private var muteInvites = false

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            VStack(alignment: .leading, spacing: 0) {
                Text(HepanRevoke.actionZh)
                    .font(NorthStarType.display(26, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("hepanRevoke.headline")
                    .accessibilityAddTraits(.isHeader)

                Text(agencyLead)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.85))
                    .padding(.top, 8)
                    .accessibilityIdentifier("hepanRevoke.agency")

                Text(peerLine)
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarGold.opacity(0.9))
                    .padding(.top, 6)
                    .accessibilityIdentifier("hepanRevoke.peer")

                Text(effectsIntro)
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarParchment.opacity(0.7))
                    .padding(.top, 16)
                    .accessibilityIdentifier("hepanRevoke.effectsIntro")

                VStack(alignment: .leading, spacing: 6) {
                    ForEach(HepanRevoke.effectLines(language: language), id: \.self) { line in
                        HStack(alignment: .top, spacing: 8) {
                            Text("·")
                                .foregroundStyle(Color.northStarGold)
                            Text(line)
                                .font(NorthStarType.body(15))
                                .foregroundStyle(Color.northStarParchment)
                        }
                    }
                }
                .padding(.top, 8)
                .accessibilityIdentifier("hepanRevoke.effects")

                Toggle(isOn: $muteInvites) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(muteLabel)
                            .font(NorthStarType.body(14))
                            .foregroundStyle(Color.northStarParchment.opacity(0.75))
                        Text(muteHint)
                            .font(NorthStarType.caption(11))
                            .foregroundStyle(Color.northStarParchment.opacity(0.45))
                    }
                }
                .tint(Color.northStarGold)
                .padding(.top, 20)
                .accessibilityIdentifier("hepanRevoke.muteToggle")

                Spacer(minLength: 28)

                // Equal-weight actions — neither is a dark-pattern primary.
                HStack(spacing: 12) {
                    Button(action: onCancel) {
                        Text(cancelLabel)
                            .font(NorthStarType.body(15, weight: .medium))
                            .foregroundStyle(Color.northStarParchment)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color.northStarParchment.opacity(0.35), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("hepanRevoke.cancel")

                    Button {
                        onConfirm(muteInvites)
                    } label: {
                        Text(confirmLabel)
                            .font(NorthStarType.body(15, weight: .medium))
                            .foregroundStyle(Color.northStarParchment)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color.northStarParchment.opacity(0.35), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("hepanRevoke.confirm")
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        .accessibilityIdentifier("hepanRevoke.sheet")
        .transaction { txn in
            if reduceMotion { txn.animation = nil }
        }
        .onAppear {
            // Always start unchecked — never pre-check block / mute.
            muteInvites = false
        }
    }

    private var agencyLead: String {
        language == .en ? HepanRevoke.agencyLeadEn : HepanRevoke.agencyLeadZh
    }

    private var peerLine: String {
        language == .en
            ? "With @\(friendUsername)"
            : "與 @\(friendUsername)"
    }

    private var effectsIntro: String {
        language == .en ? HepanRevoke.effectsIntroEn : HepanRevoke.effectsIntroZh
    }

    private var muteLabel: String {
        language == .en ? HepanRevoke.muteInvitesEn : HepanRevoke.muteInvitesZh
    }

    private var muteHint: String {
        language == .en ? HepanRevoke.muteInvitesHintEn : HepanRevoke.muteInvitesHintZh
    }

    private var cancelLabel: String {
        language == .en ? HepanRevoke.cancelEn : HepanRevoke.cancelZh
    }

    private var confirmLabel: String {
        language == .en ? HepanRevoke.confirmEn : HepanRevoke.confirmZh
    }
}
