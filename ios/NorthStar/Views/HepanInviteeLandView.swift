import SwiftUI

/// Invitee calm land → identity wow → informed accept (NS-132).
///
/// Presented as a full-screen cover from Match (or Root). Never requests
/// Contacts / Notification permission and never shows a paywall on Accept
/// for the free first friendship.
struct HepanInviteeLandView: View {
    let token: String
    let inviterDisplayName: String?
    let inviterUsername: String?
    let identitySummary: String?
    let hasChart: Bool
    let hasOnboardingDraft: Bool
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    /// True when accepting would be the free first friendship (no SoftPaywall).
    let isFreeFirstFriendship: Bool

    let onRequestBirthCapture: () -> Void
    let onResumeDraft: () -> Void
    let onAccept: () -> Void
    let onDefer: () -> Void

    @State private var step: HepanInviteeLand.Step
    @State private var didTrackLandOpen = false
    @State private var didTrackWow = false

    init(
        token: String,
        inviterDisplayName: String?,
        inviterUsername: String?,
        identitySummary: String?,
        hasChart: Bool,
        hasOnboardingDraft: Bool,
        language: AppPreferencesStore.Language,
        reduceMotion: Bool,
        isFreeFirstFriendship: Bool,
        landSeen: Bool = false,
        onRequestBirthCapture: @escaping () -> Void,
        onResumeDraft: @escaping () -> Void,
        onAccept: @escaping () -> Void,
        onDefer: @escaping () -> Void
    ) {
        self.token = token
        self.inviterDisplayName = inviterDisplayName
        self.inviterUsername = inviterUsername
        self.identitySummary = identitySummary
        self.hasChart = hasChart
        self.hasOnboardingDraft = hasOnboardingDraft
        self.language = language
        self.reduceMotion = reduceMotion
        self.isFreeFirstFriendship = isFreeFirstFriendship
        self.onRequestBirthCapture = onRequestBirthCapture
        self.onResumeDraft = onResumeDraft
        self.onAccept = onAccept
        self.onDefer = onDefer
        _step = State(
            initialValue: HepanInviteeLand.initialStep(
                hasChart: hasChart,
                landSeen: landSeen
            )
        )
    }

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            VStack(alignment: .leading, spacing: 0) {
                switch step {
                case .land:
                    landStep
                case .birthNeeded:
                    birthStep
                case .wow:
                    wowStep
                case .informedAccept:
                    informedAcceptStep
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        .accessibilityIdentifier("hepanInvitee.land")
        .transaction { txn in
            if reduceMotion { txn.animation = nil }
        }
        .onAppear {
            trackLandOpenIfNeeded()
            if step == .wow {
                trackWowIfNeeded()
            }
        }
        .onChange(of: step) { _, newStep in
            if newStep == .wow {
                trackWowIfNeeded()
            }
        }
        .onChange(of: hasChart) { _, ready in
            // Birth / draft finished while cover is up — advance to wow.
            if ready, step == .birthNeeded {
                step = HepanInviteeLand.stepAfterBirthReady()
            }
        }
    }

    // MARK: - Steps

    private var landStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(copy(zh: HepanInviteeLand.SoftCopy.landTitleZh,
                     en: HepanInviteeLand.SoftCopy.landTitleEn))
                .font(NorthStarType.display(26, weight: .medium))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("hepanInvitee.landTitle")
                .accessibilityAddTraits(.isHeader)

            Text(inviterLine)
                .font(NorthStarType.body(17, weight: .medium))
                .foregroundStyle(Color.northStarGold)
                .padding(.top, 14)
                .accessibilityIdentifier("hepanInvitee.inviter")

            Text(HepanInviteeLand.intentLine(language: language))
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                .padding(.top, 6)
                .accessibilityIdentifier("hepanInvitee.intent")

            Text(copy(zh: HepanInviteeLand.SoftCopy.landBodyZh,
                     en: HepanInviteeLand.SoftCopy.landBodyEn))
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
                .accessibilityIdentifier("hepanInvitee.landBody")

            Spacer(minLength: 24)

            Button(action: advanceFromLand) {
                Text(copy(zh: HepanInviteeLand.SoftCopy.continueZh,
                         en: HepanInviteeLand.SoftCopy.continueEn))
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .accessibilityIdentifier("hepanInvitee.landContinue")

            deferButton
        }
    }

    private var birthStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(copy(zh: HepanInviteeLand.SoftCopy.birthTitleZh,
                     en: HepanInviteeLand.SoftCopy.birthTitleEn))
                .font(NorthStarType.display(26, weight: .medium))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("hepanInvitee.birthTitle")
                .accessibilityAddTraits(.isHeader)

            Text(copy(zh: HepanInviteeLand.SoftCopy.birthBodyZh,
                     en: HepanInviteeLand.SoftCopy.birthBodyEn))
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
                .accessibilityIdentifier("hepanInvitee.birthBody")

            Spacer(minLength: 24)

            if hasOnboardingDraft {
                Button(action: onResumeDraft) {
                    Text(copy(zh: HepanInviteeLand.SoftCopy.draftResumeZh,
                             en: HepanInviteeLand.SoftCopy.draftResumeEn))
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .accessibilityIdentifier("hepanInvitee.draftResume")
            } else {
                Button(action: onRequestBirthCapture) {
                    Text(copy(zh: HepanInviteeLand.SoftCopy.birthCaptureZh,
                             en: HepanInviteeLand.SoftCopy.birthCaptureEn))
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .accessibilityIdentifier("hepanInvitee.birthCapture")
            }

            deferButton
        }
    }

    private var wowStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(copy(zh: HepanInviteeLand.SoftCopy.wowEyebrowZh,
                     en: HepanInviteeLand.SoftCopy.wowEyebrowEn))
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(2)
                .accessibilityIdentifier("hepanInvitee.wowEyebrow")

            Text(identitySummary ?? "—")
                .font(NorthStarType.display(30))
                .foregroundStyle(Color.northStarParchment)
                .padding(.top, 10)
                .accessibilityIdentifier("hepanInvitee.wowIdentity")

            Text(copy(zh: HepanInviteeLand.SoftCopy.wowConfirmZh,
                     en: HepanInviteeLand.SoftCopy.wowConfirmEn))
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
                .accessibilityIdentifier("hepanInvitee.wowConfirm")

            Spacer(minLength: 24)

            Button(action: { step = HepanInviteeLand.stepAfterWow() }) {
                Text(copy(zh: HepanInviteeLand.SoftCopy.continueZh,
                         en: HepanInviteeLand.SoftCopy.continueEn))
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .accessibilityIdentifier("hepanInvitee.wowContinue")

            deferButton
        }
    }

    private var informedAcceptStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(copy(zh: HepanInviteeLand.SoftCopy.afterTitleZh,
                     en: HepanInviteeLand.SoftCopy.afterTitleEn))
                .font(NorthStarType.display(26, weight: .medium))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("hepanInvitee.afterTitle")
                .accessibilityAddTraits(.isHeader)

            bullet(
                copy(zh: HepanInviteeLand.SoftCopy.afterSummaryZh,
                     en: HepanInviteeLand.SoftCopy.afterSummaryEn),
                id: "hepanInvitee.afterSummary"
            )
            bullet(
                copy(zh: HepanInviteeLand.SoftCopy.afterFullZh,
                     en: HepanInviteeLand.SoftCopy.afterFullEn),
                id: "hepanInvitee.afterFull"
            )
            bullet(
                copy(zh: HepanInviteeLand.SoftCopy.afterRevokeZh,
                     en: HepanInviteeLand.SoftCopy.afterRevokeEn),
                id: "hepanInvitee.afterRevoke"
            )

            Text(copy(zh: HepanInviteeLand.SoftCopy.freeNoteZh,
                     en: HepanInviteeLand.SoftCopy.freeNoteEn))
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarParchment.opacity(0.55))
                .padding(.top, 14)
                .accessibilityIdentifier("hepanInvitee.freeNote")

            Spacer(minLength: 24)

            Button(action: handleAccept) {
                Text(copy(zh: HepanInviteeLand.SoftCopy.acceptZh,
                         en: HepanInviteeLand.SoftCopy.acceptEn))
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .disabled(!HepanInviteeLand.canAccept(hasChart: hasChart))
            .accessibilityIdentifier("hepanInvitee.accept")

            deferButton
        }
    }

    private var deferButton: some View {
        Button(action: handleDefer) {
            Text(copy(zh: HepanInviteeLand.SoftCopy.deferZh,
                     en: HepanInviteeLand.SoftCopy.deferEn))
                .font(NorthStarType.body(15, weight: .medium))
                .foregroundStyle(Color.northStarParchment.opacity(0.75))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
        }
        .padding(.top, 8)
        .accessibilityIdentifier("hepanInvitee.defer")
    }

    // MARK: - Actions

    private func advanceFromLand() {
        HepanInviteeLand.markLandSeen(token: token)
        step = HepanInviteeLand.stepAfterLand(hasChart: hasChart)
    }

    private func handleAccept() {
        guard HepanInviteeLand.canAccept(hasChart: hasChart) else { return }
        // Parent must not present SoftPaywall when `isFreeFirstFriendship` is true.
        AnalyticsService.shared.trackHepanInviteeAccept()
        onAccept()
    }

    private func handleDefer() {
        AnalyticsService.shared.trackHepanInviteeDefer()
        onDefer()
    }

    private func trackLandOpenIfNeeded() {
        guard !didTrackLandOpen else { return }
        didTrackLandOpen = true
        AnalyticsService.shared.trackHepanInviteeLandOpen(
            tokenPrefix: String(token.prefix(6))
        )
    }

    private func trackWowIfNeeded() {
        guard !didTrackWow else { return }
        didTrackWow = true
        AnalyticsService.shared.trackHepanInviteeWowShown()
    }

    // MARK: - Helpers

    private var inviterLine: String {
        let name = HepanInviteeLand.inviterLabel(
            displayName: inviterDisplayName,
            username: inviterUsername,
            language: language
        )
        return language == .en ? "From \(name)" : "來自 \(name)"
    }

    private func copy(zh: String, en: String) -> String {
        language == .en ? en : zh
    }

    private func bullet(_ text: String, id: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("·")
                .foregroundStyle(Color.northStarGold)
            Text(text)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(id)
        }
        .padding(.top, 12)
    }
}
