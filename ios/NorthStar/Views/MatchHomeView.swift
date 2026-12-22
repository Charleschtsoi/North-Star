import SwiftUI
import SwiftData
import CoreImage.CIFilterBuiltins

/// 合盤 tab — add one friend + dual 八字/紫微 compatibility (NS-35 / NS-90 / NS-119).
///
/// Free plan: 1 friend comparison. Default visibility is **摘要** (dual weather);
/// full interactive 命盤 peek requires mutual 「互相可見命盤」 opt-in (NS-119).
/// NS-90: consent-first invite (QR / link) before any score is shown.
/// NS-132: invitee deep link / paste opens calm land → wow → informed accept.
struct MatchHomeView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var preferences: AppPreferencesStore
    @EnvironmentObject private var navigation: AppNavigationStore
    @EnvironmentObject private var activeProfileStore: ActiveProfileStore
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Query private var profiles: [LocalUserProfile]

    @State private var usernameDraft = ""
    @State private var addUsername = ""
    @State private var addQR = ""
    @State private var inviteTokenDraft = ""
    @State private var bundle: FriendsBundleDTO?
    @State private var selectedFriend: FriendListItemDTO?
    /// NS-91 — relationship lens (友情 default); remembered per friend.
    @State private var selectedLens: HepanRelationshipLens = .default
    @State private var compareResult: CompatibilityCompareDTO?
    /// NS-91 — presentation derived from dual payload + active lens (no reload).
    @State private var lensPresentation: HepanLensPresentation?
    @State private var activeInvite: HepanInviteDTO?
    /// NS-119 — local mirror of full-chart opt-in while editing.
    @State private var fullChartOptIn = false
    @State private var chartPeek: FriendChartPeekDTO?
    @State private var showChartPeek = false
    @State private var didTrackVisibilityDefault = false
    @State private var errorMessage: String?
    @State private var busy = false
    @State private var appear = false
    @State private var showPaywall = false
    @State private var showShareInvite = false
    /// NS-67 — day-bound 「今日可聊」 prompts for the selected compare result.
    @State private var conversationBundle: HepanConversationPromptBundle?
    /// Tracks whether `hepan_lens_view` already fired for the current compare session.
    @State private var didTrackLensView = false
    /// NS-105 — tracks whether `hepan_score_view` already fired for the current compare.
    @State private var didTrackRhythmView = false
    /// NS-105 — calm dual weather presentation (not a fate ring).
    @State private var rhythmPresentation: HepanRhythmPresentation?
    /// NS-118 — day-bound 「今日相處」 glance for the selected pair.
    @State private var todayGlance: HepanTodayGlance.Content?
    /// NS-118 — tracks whether `hepan_today_view` already fired for this compare.
    @State private var didTrackTodayView = false
    /// NS-118 — 「今日已收」 for the selected pair + day (reopen expands calmly).
    @State private var todayComplete = false
    /// NS-118 — user expanded the completed glance same day (calm reopen).
    @State private var todayExpanded = false
    /// NS-118 — at most one list 「今日可看」 highlight (dismissible).
    @State private var listTodayHighlight: HepanTodayGlance.ListHighlight?
    /// NS-133 — 「何以如此」 dual provenance for weather / today glance.
    @State private var whyProvenance: HepanWhyProvenance.Content?
    /// NS-104 — consume soft-invite → auto-mint composer once per pending flag.
    @State private var didConsumeSoftInviteComposer = false
    /// NS-132 — invitee land cover (deep link / paste).
    @State private var showInviteeLand = false
    /// NS-132 — peeked invite metadata for land (inviter display only).
    @State private var inviteePeek: HepanInviteDTO?
    /// NS-132 — hide cover while user finishes birth / draft without clearing token.
    @State private var inviteeLandSuspendedForBirth = false
    /// NS-146 — calm 解除合盤 confirm sheet.
    @State private var showRevokeConfirm = false
    /// NS-146 — friend pending revoke (sheet target).
    @State private var revokeTarget: FriendListItemDTO?
    /// NS-146 — one-line 「已解除」 toast after success.
    @State private var revokeToast: String?

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground(accent: .northStarGold)
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 28) {
                        header
                        if let me = bundle?.me {
                            identityCard(me)
                            if showsEmptyInviteState {
                                HepanInviteEmptyState(
                                    onInvite: { Task { await createInvite() } },
                                    language: preferences.language
                                )
                            }
                            inviteShareSection
                            outgoingInvitesSection
                            addFriendSection
                            acceptInviteSection
                            pendingSection
                            todayListHighlightSection
                            friendsSection
                            if let friend = selectedFriend {
                                compareSection(friend)
                            }
                            contactsSyncSection
                        } else {
                            claimUsernameSection
                        }
                        if let errorMessage {
                            Text(errorMessage)
                                .font(NorthStarType.body(14))
                                .foregroundStyle(Color.northStarCinnabar)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 12)
                    .padding(.bottom, 48)
                    .opacity(appear ? 1 : 0)
                }
            }
            .navigationBarHidden(true)
            .task {
                await refresh()
                await consumePendingSoftInviteComposerIfNeeded()
                await presentInviteeLandIfNeeded()
            }
            .onAppear {
                // NS-104 — only seal when 合盤 is the selected tab (avoid TabView preload).
                if navigation.selectedTab == .match {
                    HepanSoftInvite.markManualMatchVisit()
                }
                withAnimation(.easeOut(duration: 0.8)) { appear = true }
                Task { await presentInviteeLandIfNeeded() }
            }
            .onChange(of: navigation.selectedTab) { _, tab in
                guard tab == .match else { return }
                HepanSoftInvite.markManualMatchVisit()
                Task {
                    await consumePendingSoftInviteComposerIfNeeded()
                    await presentInviteeLandIfNeeded()
                }
            }
            .onChange(of: navigation.pendingHepanInviteComposer) { _, pending in
                guard pending else { return }
                Task { await consumePendingSoftInviteComposerIfNeeded() }
            }
            .onChange(of: navigation.pendingHepanInviteToken) { _, token in
                guard token != nil else { return }
                Task { await presentInviteeLandIfNeeded() }
            }
            .sheet(isPresented: $showPaywall) {
                SoftPaywallView(highlight: .unlimitedFriends)
                    .environmentObject(environment.entitlementStore)
            }
            .sheet(isPresented: $showShareInvite) {
                if let link = activeInvite?.deepLink {
                    ActivityShareSheet(activityItems: [link])
                }
            }
            .sheet(isPresented: $showChartPeek) {
                if let peek = chartPeek {
                    HepanFriendChartPeekView(
                        username: peek.username,
                        dayMasterStem: peek.chart.dayMasterStem,
                        mingGongStars: peek.chart.mingGongStars,
                        language: preferences.language,
                        onDismiss: { showChartPeek = false }
                    )
                    .presentationDetents([.medium])
                }
            }
            .sheet(isPresented: $showRevokeConfirm, onDismiss: {
                revokeTarget = nil
            }) {
                if let target = revokeTarget {
                    HepanRevokeConfirmSheet(
                        friendUsername: target.username,
                        language: preferences.language,
                        reduceMotion: accessibilityReduceMotion,
                        onCancel: { showRevokeConfirm = false },
                        onConfirm: { muteInvites in
                            showRevokeConfirm = false
                            Task { await revoke(target, muteInvites: muteInvites) }
                        }
                    )
                    .presentationDetents([.medium])
                }
            }
            .overlay(alignment: .bottom) {
                if let revokeToast {
                    Text(revokeToast)
                        .font(NorthStarType.body(14, weight: .medium))
                        .foregroundStyle(Color.northStarInk)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Color.northStarGold.opacity(0.92))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .padding(.bottom, 28)
                        .accessibilityIdentifier("hepanRevoke.toast")
                        .transition(.opacity)
                }
            }
            .fullScreenCover(isPresented: $showInviteeLand) {
                inviteeLandCover
            }
        }
    }

    /// NS-132 — invitee land cover (no Contacts / Notification / SoftPaywall).
    @ViewBuilder
    private var inviteeLandCover: some View {
        if let token = navigation.pendingHepanInviteToken {
            let identity = inviteeIdentitySummary
            HepanInviteeLandView(
                token: token,
                inviterDisplayName: inviteePeek?.inviterDisplayName,
                inviterUsername: inviteePeek?.inviterUsername,
                identitySummary: identity,
                hasChart: identity != nil,
                hasOnboardingDraft: OnboardingDraftStore.draft() != nil,
                language: preferences.language,
                reduceMotion: accessibilityReduceMotion,
                isFreeFirstFriendship: (bundle?.friends.count ?? 0) < 1,
                landSeen: HepanInviteeLand.hasSeenLand(token: token),
                onRequestBirthCapture: {
                    inviteeLandSuspendedForBirth = true
                    showInviteeLand = false
                    navigation.selectedTab = .charts
                },
                onResumeDraft: {
                    inviteeLandSuspendedForBirth = true
                    showInviteeLand = false
                    navigation.selectedTab = .charts
                },
                onAccept: {
                    Task { await acceptInviteeLand(token: token) }
                },
                onDefer: {
                    showInviteeLand = false
                    navigation.clearPendingHepanInviteToken()
                    inviteePeek = nil
                    inviteeLandSuspendedForBirth = false
                    // Chart / draft intentionally untouched.
                }
            )
        }
    }

    private var inviteeIdentitySummary: String? {
        guard let profile = activeProfileStore.resolve(from: profiles) else { return nil }
        return DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart),
            profile: profile
        )?.summary
    }

    /// Empty 合盤: no accepted friends and no pending outgoing — show calm CTA.
    private var showsEmptyInviteState: Bool {
        let friendsEmpty = bundle?.friends.isEmpty ?? true
        let outgoingEmpty = bundle?.pendingOutgoingInvites.isEmpty ?? true
        return friendsEmpty && outgoingEmpty && activeInvite == nil
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Brand.appName)
                .font(NorthStarType.display(34))
                .foregroundStyle(Color.northStarParchment)
            Text("合盤")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(2)
            Text("用八字與紫微一起看你們的相處節奏。免費版可合一位朋友。")
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.75))
                .lineSpacing(4)
        }
    }

    private var claimUsernameSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("設定使用者名稱")
                .font(NorthStarType.display(22))
                .foregroundStyle(Color.northStarParchment)
            Text("朋友可用使用者名稱或掃描你的 QR 邀請加入。通訊錄為選用。")
                .font(NorthStarType.body(14))
                .foregroundStyle(Color.northStarParchment.opacity(0.7))
            TextField("username", text: $usernameDraft)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(12)
                .background(Color.northStarInkElevated)
                .foregroundStyle(Color.northStarParchment)
            Button(busy ? "處理中…" : "確認") {
                Task { await claimUsername() }
            }
            .buttonStyle(.plain)
            .font(NorthStarType.body(16, weight: .medium))
            .foregroundStyle(Color.northStarInk)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(Color.northStarGold)
            .disabled(busy || usernameDraft.count < 3)
        }
    }

    private func identityCard(_ me: ClaimUsernameResponseDTO) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("@\(me.username)")
                .font(NorthStarType.display(24))
                .foregroundStyle(Color.northStarParchment)
            Text("免費合盤上限：\(bundle?.freeFriendLimit ?? 1) 位朋友")
                .font(NorthStarType.body(13))
                .foregroundStyle(Color.northStarParchment.opacity(0.65))
        }
    }

    @ViewBuilder
    private var inviteShareSection: some View {
        if let invite = activeInvite {
            VStack(alignment: .leading, spacing: 12) {
                Text(HepanInviteCopy.shareSheetHintZh)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                if let image = qrImage(invite.deepLink) {
                    Image(uiImage: image)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 160, height: 160)
                        .padding(12)
                        .background(Color.northStarParchment)
                        .accessibilityIdentifier("hepan.invite.qr")
                }
                Text(invite.deepLink)
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    .textSelection(.enabled)
                    .accessibilityIdentifier("hepan.invite.deepLink")
                Button("分享邀請連結") {
                    showShareInvite = true
                }
                .font(NorthStarType.body(15, weight: .medium))
                .foregroundStyle(Color.northStarGold)
            }
        }
    }

    @ViewBuilder
    private var outgoingInvitesSection: some View {
        if let outgoing = bundle?.pendingOutgoingInvites, !outgoing.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(HepanInviteCopy.pendingOutgoingZh)
                    .font(NorthStarType.display(20))
                    .foregroundStyle(Color.northStarParchment)
                ForEach(outgoing) { invite in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(invite.status == "expired"
                                 ? HepanInviteCopy.expiredQuietZh
                                 : HepanInviteCopy.pendingOutgoingZh)
                                .font(NorthStarType.body(14))
                                .foregroundStyle(Color.northStarParchment.opacity(0.8))
                            Text(invite.deepLink)
                                .font(NorthStarType.caption(11))
                                .foregroundStyle(Color.northStarParchment.opacity(0.5))
                                .lineLimit(1)
                        }
                        Spacer()
                        if invite.status == "expired" {
                            Button(HepanInviteCopy.resendZh) {
                                Task { await resendInvite(invite) }
                            }
                            .foregroundStyle(Color.northStarGold)
                        } else {
                            Button("顯示") {
                                activeInvite = invite
                            }
                            .foregroundStyle(Color.northStarGold)
                        }
                    }
                    .font(NorthStarType.body(15))
                }
            }
        }
    }

    private var acceptInviteSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("收到邀請？")
                .font(NorthStarType.display(20))
                .foregroundStyle(Color.northStarParchment)
            TextField("貼上邀請連結或 token", text: $inviteTokenDraft)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(12)
                .background(Color.northStarInkElevated)
                .foregroundStyle(Color.northStarParchment)
            // NS-132 — paste opens invitee land (not a silent one-tap accept).
            Button("打開邀請") {
                Task { await openPastedInviteeLand() }
            }
            .buttonStyle(.plain)
            .font(NorthStarType.body(15, weight: .medium))
            .foregroundStyle(Color.northStarGold)
            .accessibilityIdentifier("hepan.invitee.pasteOpen")
        }
    }

    private var contactsSyncSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: Binding(
                get: { bundle?.contactsSync.optIn ?? false },
                set: { newValue in Task { await setContactsOptIn(newValue) } }
            )) {
                Text(HepanInviteCopy.contactsOptInZh)
                    .foregroundStyle(Color.northStarParchment)
            }
            .tint(Color.northStarGold)
            Text(HepanInviteCopy.contactsNeverAutoZh)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarParchment.opacity(0.55))
        }
    }

    private var addFriendSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("加入朋友")
                .font(NorthStarType.display(22))
                .foregroundStyle(Color.northStarParchment)
            TextField("使用者名稱", text: $addUsername)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(12)
                .background(Color.northStarInkElevated)
                .foregroundStyle(Color.northStarParchment)
            Button("以使用者名稱加入") {
                Task { await addFriend(username: addUsername, qr: nil) }
            }
            .buttonStyle(.plain)
            .font(NorthStarType.body(15, weight: .medium))
            .foregroundStyle(Color.northStarGold)
            TextField("貼上 QR 內容", text: $addQR)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(12)
                .background(Color.northStarInkElevated)
                .foregroundStyle(Color.northStarParchment)
            Button("以 QR 加入") {
                Task { await addFriend(username: nil, qr: addQR) }
            }
            .buttonStyle(.plain)
            .font(NorthStarType.body(15, weight: .medium))
            .foregroundStyle(Color.northStarGold)
        }
    }

    @ViewBuilder
    private var pendingSection: some View {
        if let pending = bundle?.pendingIncoming, !pending.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("待確認邀請")
                    .font(NorthStarType.display(20))
                    .foregroundStyle(Color.northStarParchment)
                ForEach(pending) { req in
                    HStack {
                        Text("@\(req.username)")
                            .foregroundStyle(Color.northStarParchment)
                        Spacer()
                        Button("接受") {
                            Task { await respond(to: req, accept: true) }
                        }
                        .foregroundStyle(Color.northStarGold)
                        Button("婉拒") {
                            Task { await respond(to: req, accept: false) }
                        }
                        .foregroundStyle(Color.northStarParchment.opacity(0.6))
                    }
                    .font(NorthStarType.body(15))
                }
            }
        }
    }

    /// NS-118 — at most one calm 「今日可看」 doorway; never red unread / FOMO counts.
    @ViewBuilder
    private var todayListHighlightSection: some View {
        if let listTodayHighlight {
            HepanTodayListHighlightView(
                highlight: listTodayHighlight,
                language: preferences.language,
                onOpen: {
                    if let friend = bundle?.friends.first(where: {
                        $0.userId == listTodayHighlight.friendId
                    }) {
                        selectFriend(friend)
                    }
                },
                onDismiss: {
                    HepanTodayGlance.dismissListHighlight(dayKey: listTodayHighlight.dayKey)
                    AnalyticsService.shared.trackHepanTodayListHighlightDismiss(
                        dayKey: listTodayHighlight.dayKey
                    )
                    self.listTodayHighlight = nil
                }
            )
        }
    }

    @ViewBuilder
    private var friendsSection: some View {
        if let friends = bundle?.friends {
            // NS-105 — never sort/rank friends by overall dual score on Home.
            let listed = HepanRhythmScoreMapper.friendsWithoutScoreRanking(friends)
            VStack(alignment: .leading, spacing: 10) {
                Text("已合盤朋友")
                    .font(NorthStarType.display(20))
                    .foregroundStyle(Color.northStarParchment)
                if listed.isEmpty {
                    EmptyView()
                } else {
                    ForEach(listed) { friend in
                        Button {
                            selectFriend(friend)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("@\(friend.username)")
                                        .font(NorthStarType.body(16, weight: .medium))
                                    Text(friend.canCompare ? "可合盤（摘要）" : "需雙方開啟摘要分享")
                                        .font(NorthStarType.caption(12))
                                        .foregroundStyle(Color.northStarGold.opacity(0.85))
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(Color.northStarParchment.opacity(0.4))
                            }
                            .foregroundStyle(Color.northStarParchment)
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                        // NS-118 — never paint red unread badges on friend rows.
                        // NS-146 — 解除合盤 lives on friend detail (confirm sheet), not a naked list tap.
                    }
                }
            }
        }
    }

    private func selectFriend(_ friend: FriendListItemDTO) {
        selectedFriend = friend
        compareResult = nil
        conversationBundle = nil
        lensPresentation = nil
        rhythmPresentation = nil
        todayGlance = nil
        chartPeek = nil
        didTrackLensView = false
        didTrackRhythmView = false
        didTrackTodayView = false
        didTrackVisibilityDefault = false
        todayExpanded = false
        fullChartOptIn = friend.myFullChartOptIn || friend.myPermissions.fullChartOptIn
        // NS-91 — restore last lens for this pair (default 友情).
        selectedLens = HepanLensPreferenceStore.shared.lens(for: friend.userId)
        let dayKey = HepanTodayGlance.dayKey()
        todayComplete = HepanTodayGlance.isRead(friendId: friend.userId, dayKey: dayKey)
        // NS-119 — summary compare is useful by default after accept.
        if friend.canCompare {
            Task { await compare(with: friend) }
        }
    }

    private func compareSection(_ friend: FriendListItemDTO) -> some View {
        let scope = HepanVisibilityScope.from(friend: friend)
        return VStack(alignment: .leading, spacing: 14) {
            Text("與 @\(friend.username) 合盤")
                .font(NorthStarType.display(22))
                .foregroundStyle(Color.northStarParchment)

            // NS-119 — 摘要 default · mutual full 命盤 opt-in (replaces 八字/紫微 share toggles).
            HepanVisibilityScopeView(
                scope: scope,
                myOptIn: fullChartOptIn,
                theirOptIn: friend.theirFullChartOptIn || friend.theirPermissions.fullChartOptIn,
                language: preferences.language,
                canPeek: friend.canViewFullChart || scope == .mutualFull,
                onToggleFull: { enabled in
                    fullChartOptIn = enabled
                    Task { await updateFullChartOptIn(for: friend, enabled: enabled) }
                },
                onPeek: {
                    Task { await peekFriendChart(friend) }
                },
                onAppearTrack: {
                    guard !didTrackVisibilityDefault else { return }
                    didTrackVisibilityDefault = true
                    AnalyticsService.shared.trackHepanVisibilityDefaultView(
                        friendId: friend.userId,
                        scope: scope.analyticsValue
                    )
                }
            )
            .accessibilityIdentifier("hepan.visibility.card")

            // NS-146 — primary 解除合盤 in friend detail / settings (free; never SoftPaywall).
            Button {
                openRevokeConfirm(for: friend)
            } label: {
                Text(HepanRevoke.actionZh)
                    .font(NorthStarType.body(15, weight: .medium))
                    .foregroundStyle(Color.northStarParchment.opacity(0.75))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.northStarParchment.opacity(0.3), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("hepanRevoke.open")
            .accessibilityHint(HepanRevoke.agencyLeadZh)

            // NS-91 — segmented lens (友情 default). Switching after compare
            // retargets headline / factors / 「今日可聊」 in-session — no reload.
            HepanRelationshipLensControl(
                selection: $selectedLens,
                language: preferences.language,
                onSelect: { lens in
                    applyLens(lens, friend: friend, trackSwitch: compareResult != nil)
                }
            )

            Button(busy ? "計算中…" : "查看雙盤分數") {
                Task { await compare(with: friend) }
            }
            .buttonStyle(.plain)
            .font(NorthStarType.body(16, weight: .medium))
            .foregroundStyle(Color.northStarInk)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(Color.northStarCinnabar)
            .disabled(busy)

            // NS-105 — dual weather rhythm (八字 / 紫微) as primary; numerics behind 「細節」.
            // Never SoftPaywall-tease “bad news”; free 1-friend still sees full dual rows.
            // Composition: NS-147 friction (when hard) → NS-105 weather → NS-133 「何以如此」
            // → NS-118 「今日相處」 → NS-67 prompts.
            if let compare = compareResult, let rhythmPresentation {
                let friction = HepanFrictionSignal.composition(
                    from: compare,
                    lens: selectedLens,
                    friendUsername: friend.username
                )
                if let friction {
                    // NS-147 — 「難處天氣」: one lead + one 「可選」 care move; never doom %.
                    // Provenance stays on the NS-133 control below — hop omitted so we
                    // never ship a dead button. Birth / peer 忌 never appear here.
                    HepanFrictionCompositionView(
                        composition: friction,
                        language: preferences.language,
                        reduceMotion: accessibilityReduceMotion,
                        onOpenProvenance: nil,
                        onShown: {
                            AnalyticsService.shared.trackHepanFrictionShown(
                                trigger: friction.trigger.rawValue,
                                lowMeterCount: friction.lowMeterCount,
                                hasPrimaryChongXing: friction.hasPrimaryChongXing,
                                lens: selectedLens.analyticsValue
                            )
                        },
                        onOptionalMoveTapped: {
                            AnalyticsService.shared.trackHepanFrictionOptionalMoveTapped(
                                trigger: friction.trigger.rawValue,
                                lens: selectedLens.analyticsValue
                            )
                        }
                    )
                    .accessibilityIdentifier("hepanFriction.surface.match")
                }

                HepanRhythmScoreView(
                    presentation: rhythmPresentation,
                    language: preferences.language,
                    onView: {
                        guard !didTrackRhythmView else { return }
                        didTrackRhythmView = true
                        AnalyticsService.shared.trackHepanScoreView(
                            lens: selectedLens.analyticsValue,
                            friendId: friend.userId
                        )
                    },
                    onDetailExpand: {
                        AnalyticsService.shared.trackHepanScoreDetailExpand(
                            lens: selectedLens.analyticsValue,
                            friendId: friend.userId
                        )
                    },
                    isFriction: friction != nil
                )
                .accessibilityIdentifier("hepan.lens.detail")

                // NS-133 — calm 「何以如此」 near weather / today glance (finite sheet).
                if let whyProvenance {
                    HepanWhyProvenanceView(
                        content: whyProvenance,
                        language: preferences.language,
                        reduceMotion: accessibilityReduceMotion,
                        onOpenSelfChart: {
                            // Self chart only (NS-69) — never friend full grid unless NS-119 mutual.
                            navigation.selectedTab = .charts
                        },
                        onOpen: { dualShown in
                            AnalyticsService.shared.trackHepanWhyOpen(
                                friendId: whyProvenance.friendId,
                                lens: selectedLens.analyticsValue,
                                dualShown: dualShown
                            )
                        },
                        onComplete: {
                            AnalyticsService.shared.trackHepanWhyComplete(
                                friendId: whyProvenance.friendId,
                                lens: selectedLens.analyticsValue
                            )
                        },
                        onDualShown: {
                            AnalyticsService.shared.trackHepanWhyDualShown(
                                friendId: whyProvenance.friendId,
                                lens: selectedLens.analyticsValue
                            )
                        }
                    )
                    .accessibilityIdentifier("hepan.why.control")
                }

                // NS-118 — day-bound 「今日相處」 (finite; free full glance).
                if let todayGlance {
                    HepanTodayGlanceView(
                        content: todayGlance,
                        language: preferences.language,
                        isComplete: HepanTodayGlance.shouldPresentComplete(
                            isRead: todayComplete,
                            userExpanded: todayExpanded
                        ),
                        onView: {
                            guard !didTrackTodayView else { return }
                            didTrackTodayView = true
                            AnalyticsService.shared.trackHepanTodayView(
                                friendId: todayGlance.friendId,
                                dayKey: todayGlance.dayKey,
                                lens: selectedLens.analyticsValue
                            )
                        },
                        onComplete: {
                            HepanTodayGlance.markRead(
                                friendId: todayGlance.friendId,
                                dayKey: todayGlance.dayKey
                            )
                            todayComplete = true
                            todayExpanded = false
                            AnalyticsService.shared.trackHepanTodayComplete(
                                friendId: todayGlance.friendId,
                                dayKey: todayGlance.dayKey
                            )
                        },
                        onReopen: {
                            todayExpanded = true
                        }
                    )
                    .accessibilityIdentifier("hepan.today.card")
                }

                // NS-67 — 「今日可聊」 conversation starters (lens-retargeted).
                if let conversationBundle {
                    HepanConversationPromptCard(
                        bundle: conversationBundle,
                        language: preferences.language,
                        onView: {
                            AnalyticsService.shared.trackHepanPromptView(
                                friendId: conversationBundle.friendId,
                                category: conversationBundle.category,
                                dayKey: conversationBundle.dayKey
                            )
                        },
                        onShare: {
                            AnalyticsService.shared.trackHepanPromptShare(
                                friendId: conversationBundle.friendId,
                                category: conversationBundle.category,
                                dayKey: conversationBundle.dayKey
                            )
                        }
                    )
                    .accessibilityIdentifier("hepanPrompt.card")
                }
            }
        }
    }

    // MARK: - Networking

    @MainActor
    private func refresh() async {
        guard let token = environment.authSessionStore.bearerToken else {
            errorMessage = "請先登入後使用合盤"
            return
        }
        do {
            bundle = try await environment.apiClient.fetchFriends(accessToken: token)
            // NS-118 — rotate ≤1 calm list highlight among accepted friends (no FOMO).
            refreshListTodayHighlight()
            errorMessage = nil
            if let chart = environment.chart {
                let identity = ChartIdentityDTO(
                    dayMasterStem: String(chart.identity.dayMaster.prefix(1)),
                    dayMasterElement: chart.bazi.dayMaster.elementZh,
                    mingGongStars: chart.identity.mingGongStars
                )
                _ = try? await environment.apiClient.upsertFriendChart(
                    identity,
                    accessToken: token
                )
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func claimUsername() async {
        guard let token = environment.authSessionStore.bearerToken else { return }
        busy = true
        defer { busy = false }
        do {
            _ = try await environment.apiClient.claimFriendUsername(
                ClaimUsernameRequestBody(username: usernameDraft, displayName: nil),
                accessToken: token
            )
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// NS-104 — soft invite handoff opens NS-90 invite (QR / link), never Contacts.
    @MainActor
    private func consumePendingSoftInviteComposerIfNeeded() async {
        guard !didConsumeSoftInviteComposer else { return }
        guard navigation.consumePendingHepanInviteComposer() else { return }
        didConsumeSoftInviteComposer = true
        HepanSoftInvite.markManualMatchVisit()
        await createInvite(fromSoftInvite: true)
    }

    @MainActor
    private func createInvite(fromSoftInvite: Bool = false) async {
        guard let token = environment.authSessionStore.bearerToken else { return }
        if !environment.entitlementStore.allows(.unlimitedFriends) {
            let accepted = bundle?.friends.count ?? 0
            if accepted >= environment.entitlementStore.snapshot.freeFriendLimit {
                // Soft-invite path never presents a paywall gate on the sheet itself;
                // Match empty CTA may still surface SoftPaywall when over limit.
                if !fromSoftInvite {
                    showPaywall = true
                }
                errorMessage = "免費版可合一位朋友。升級星命方案可解鎖更多合盤。"
                return
            }
        }
        busy = true
        defer { busy = false }
        do {
            let invite = try await environment.apiClient.createHepanInvite(accessToken: token)
            // Guard: share payload must stay birth-free.
            precondition(HepanInviteLink.payloadContainsNoBirthData(invite.deepLink))
            activeInvite = invite
            AnalyticsService.shared.trackHepanInviteSent(tokenPrefix: String(invite.token.prefix(6)))
            await refresh()
            errorMessage = nil
            // Soft-invite accept path: surface the share sheet immediately (QR / link).
            if fromSoftInvite {
                showShareInvite = true
            }
        } catch {
            errorMessage = error.localizedDescription
            if !fromSoftInvite,
               error.localizedDescription.localizedCaseInsensitiveContains("limit")
                || error.localizedDescription.contains("免費")
            {
                showPaywall = true
            }
        }
    }

    /// NS-132 — paste / typed token opens invitee land (informed accept path).
    @MainActor
    private func openPastedInviteeLand() async {
        let raw = inviteTokenDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        let token = HepanInviteLink.isInviteDeepLink(raw)
            ? HepanInviteLink.token(from: raw)
            : raw
        navigation.openHepanInviteeLand(token: token)
        inviteTokenDraft = ""
        await presentInviteeLandIfNeeded()
    }

    /// NS-132 — present land when a pending token exists and birth suspend is clear.
    @MainActor
    private func presentInviteeLandIfNeeded() async {
        guard let token = navigation.pendingHepanInviteToken, !token.isEmpty else {
            showInviteeLand = false
            return
        }
        // Resume after birth / draft if identity is ready.
        if inviteeLandSuspendedForBirth {
            if inviteeIdentitySummary != nil {
                inviteeLandSuspendedForBirth = false
            } else {
                return
            }
        }
        guard !showInviteeLand else { return }
        if let access = environment.authSessionStore.bearerToken {
            do {
                inviteePeek = try await environment.apiClient.peekHepanInvite(
                    token: token,
                    accessToken: access
                )
            } catch {
                // Land still opens with fallback inviter label.
                inviteePeek = nil
            }
        }
        showInviteeLand = true
    }

    /// NS-132 — Accept from informed land → NS-90 consent path (no SoftPaywall).
    @MainActor
    private func acceptInviteeLand(token: String) async {
        guard let access = environment.authSessionStore.bearerToken else { return }
        // Never present SoftPaywall on this Accept path (free first friendship AC).
        busy = true
        defer { busy = false }
        do {
            let body = AcceptInviteRequestBody(token: token, deepLink: nil)
            _ = try await environment.apiClient.acceptHepanInvite(body, accessToken: access)
            AnalyticsService.shared.trackHepanInviteAccepted()
            AnalyticsService.shared.trackFriendAdd(method: "invite")
            showInviteeLand = false
            navigation.clearPendingHepanInviteToken()
            inviteePeek = nil
            inviteeLandSuspendedForBirth = false
            await refresh()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            if error.localizedDescription.localizedCaseInsensitiveContains("expired")
                || error.localizedDescription.contains("過期")
            {
                AnalyticsService.shared.trackHepanInviteExpired()
            }
        }
    }

    @MainActor
    private func resendInvite(_ invite: HepanInviteDTO) async {
        guard let token = environment.authSessionStore.bearerToken else { return }
        do {
            let fresh = try await environment.apiClient.resendHepanInvite(
                ResendInviteRequestBody(token: invite.token),
                accessToken: token
            )
            activeInvite = fresh
            AnalyticsService.shared.trackHepanInviteSent(tokenPrefix: String(fresh.token.prefix(6)))
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// NS-146 — open equal-weight confirm sheet (analytics opened; no SoftPaywall).
    private func openRevokeConfirm(for friend: FriendListItemDTO) {
        revokeTarget = friend
        showRevokeConfirm = true
        AnalyticsService.shared.trackHepanRevokeOpened()
    }

    @MainActor
    private func revoke(_ friend: FriendListItemDTO, muteInvites: Bool = false) async {
        guard let token = environment.authSessionStore.bearerToken else { return }
        do {
            try await environment.apiClient.revokeFriend(
                friendId: friend.userId,
                accessToken: token
            )
            if muteInvites {
                HepanRevoke.InviteMuteStore.mute(friendId: friend.userId)
            }
            AnalyticsService.shared.trackHepanRevokeConfirmed()
            // Clear local peer caches same session — no stale 今日相處 / compare.
            if selectedFriend?.userId == friend.userId {
                selectedFriend = nil
                compareResult = nil
                conversationBundle = nil
                lensPresentation = nil
                rhythmPresentation = nil
                todayGlance = nil
                whyProvenance = nil
                chartPeek = nil
                showChartPeek = false
                didTrackLensView = false
                didTrackRhythmView = false
                didTrackTodayView = false
                didTrackVisibilityDefault = false
                todayComplete = false
                todayExpanded = false
            }
            if listTodayHighlight?.friendId == friend.userId {
                listTodayHighlight = nil
            }
            await refresh()
            let toast = preferences.language == .en
                ? HepanRevoke.toastDoneEn
                : HepanRevoke.toastDoneZh
            withAnimation(.easeOut(duration: accessibilityReduceMotion ? 0 : 0.25)) {
                revokeToast = toast
            }
            Task {
                try? await Task.sleep(nanoseconds: 1_800_000_000)
                await MainActor.run {
                    withAnimation(.easeOut(duration: accessibilityReduceMotion ? 0 : 0.2)) {
                        revokeToast = nil
                    }
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func setContactsOptIn(_ optIn: Bool) async {
        guard let token = environment.authSessionStore.bearerToken else { return }
        do {
            let updated = try await environment.apiClient.updateContactsSync(
                ContactsSyncRequestBody(optIn: optIn),
                accessToken: token
            )
            // Never auto-send — product hard rule.
            precondition(updated.autoSendInvites == false)
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func addFriend(username: String?, qr: String?) async {
        guard let token = environment.authSessionStore.bearerToken else { return }
        if !environment.entitlementStore.allows(.unlimitedFriends) {
            let accepted = bundle?.friends.count ?? 0
            if accepted >= environment.entitlementStore.snapshot.freeFriendLimit {
                showPaywall = true
                errorMessage = "免費版可合一位朋友。升級星命方案可解鎖更多合盤。"
                return
            }
        }
        busy = true
        defer { busy = false }
        do {
            let body = AddFriendRequestBody(
                username: username?.isEmpty == false ? username : nil,
                qrPayload: qr?.isEmpty == false ? qr : nil
            )
            _ = try await environment.apiClient.addFriend(body, accessToken: token)
            // NS-50 — friend_add funnel (合盤 social layer).
            let method = (username?.isEmpty == false) ? "username" : "qr"
            AnalyticsService.shared.trackFriendAdd(method: method)
            addUsername = ""
            addQR = ""
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
            if error.localizedDescription.localizedCaseInsensitiveContains("limit")
                || error.localizedDescription.contains("免費")
            {
                showPaywall = true
            }
        }
    }

    @MainActor
    private func respond(to req: PendingFriendRequestDTO, accept: Bool) async {
        guard let token = environment.authSessionStore.bearerToken else { return }
        do {
            _ = try await environment.apiClient.respondFriend(
                RespondFriendRequestBody(requesterId: req.requesterId, accept: accept),
                accessToken: token
            )
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func updateFullChartOptIn(for friend: FriendListItemDTO, enabled: Bool) async {
        guard let token = environment.authSessionStore.bearerToken else { return }
        let previousScope = HepanVisibilityScope.from(friend: friend)
        do {
            _ = try await environment.apiClient.updateFriendSharePermissions(
                SharePermissionsRequestBody(
                    friendId: friend.userId,
                    shareSummary: true,
                    fullChartOptIn: enabled
                ),
                accessToken: token
            )
            await refresh()
            if let refreshed = bundle?.friends.first(where: { $0.userId == friend.userId }) {
                selectedFriend = refreshed
                fullChartOptIn = refreshed.myFullChartOptIn
                    || refreshed.myPermissions.fullChartOptIn
                let newScope = HepanVisibilityScope.from(friend: refreshed)
                if enabled {
                    if newScope == .mutualFull {
                        AnalyticsService.shared.trackHepanVisibilityMutualEnabled(
                            friendId: friend.userId
                        )
                    } else if newScope == .pendingFull {
                        AnalyticsService.shared.trackHepanVisibilityOptInPending(
                            friendId: friend.userId
                        )
                    }
                } else if previousScope == .mutualFull || previousScope == .pendingFull {
                    AnalyticsService.shared.trackHepanVisibilityRevoked(
                        friendId: friend.userId
                    )
                }
            }
        } catch {
            errorMessage = error.localizedDescription
            fullChartOptIn = !enabled
        }
    }

    @MainActor
    private func peekFriendChart(_ friend: FriendListItemDTO) async {
        guard let token = environment.authSessionStore.bearerToken else { return }
        do {
            let peek = try await environment.apiClient.peekFriendChart(
                friendId: friend.userId,
                accessToken: token
            )
            chartPeek = peek
            showChartPeek = true
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func compare(with friend: FriendListItemDTO) async {
        guard let token = environment.authSessionStore.bearerToken else { return }
        busy = true
        defer { busy = false }
        do {
            // Fetch dual payload once; lens is a presentation layer (NS-91).
            let result = try await environment.apiClient.compareFriend(
                CompareFriendRequestBody(
                    friendId: friend.userId,
                    category: selectedLens.rawValue
                ),
                accessToken: token
            )
            compareResult = result
            applyLens(selectedLens, friend: friend, trackSwitch: false)
            if !didTrackLensView {
                AnalyticsService.shared.trackHepanLensView(
                    lens: selectedLens.analyticsValue,
                    friendId: friend.userId
                )
                didTrackLensView = true
            }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Apply relationship lens to the current dual payload without network reload.
    @MainActor
    private func applyLens(
        _ lens: HepanRelationshipLens,
        friend: FriendListItemDTO,
        trackSwitch: Bool
    ) {
        selectedLens = lens
        HepanLensPreferenceStore.shared.setLens(lens, for: friend.userId)
        guard let compareResult else {
            lensPresentation = nil
            rhythmPresentation = nil
            conversationBundle = nil
            todayGlance = nil
            whyProvenance = nil
            return
        }
        lensPresentation = HepanLensPresentation.make(
            compare: compareResult,
            lens: lens,
            friendUsername: friend.username
        )
        // NS-105 — reweight weather emphasis without a pass/fail verdict flip.
        rhythmPresentation = HepanRhythmPresentation.make(
            compare: compareResult,
            lens: lens,
            friendUsername: friend.username,
            isPremium: environment.entitlementStore.allows(.unlimitedFriends)
        )
        // NS-118 — day-bound 「今日相處」 under active lens (not a natal dump).
        todayGlance = HepanTodayGlance.resolve(
            compare: compareResult,
            friendId: friend.userId,
            friendUsername: friend.username,
            lens: lens
        )
        // NS-133 — dual 「何以如此」 from summary dynamics (never friend birth dump).
        whyProvenance = HepanWhyProvenance.resolve(
            compare: compareResult,
            friendId: friend.userId,
            friendUsername: friend.username,
            lens: lens,
            allowsSelfChartHop: true
        )
        let dayKey = todayGlance?.dayKey ?? HepanTodayGlance.dayKey()
        todayComplete = HepanTodayGlance.isRead(friendId: friend.userId, dayKey: dayKey)
        conversationBundle = HepanConversationPromptLibrary.resolve(
            compare: compareResult,
            friendId: friend.userId,
            friendUsername: friend.username,
            dayMasterStem: environment.chart.map {
                String($0.identity.dayMaster.prefix(1))
            },
            mingGongStars: environment.chart?.identity.mingGongStars ?? [],
            lens: lens
        )
        if trackSwitch {
            AnalyticsService.shared.trackHepanLensSwitch(
                lens: lens.analyticsValue,
                friendId: friend.userId
            )
        }
    }

    /// NS-118 — deterministic Friend-of-the-Day; snooze lasts until next local day.
    private func refreshListTodayHighlight() {
        guard let friends = bundle?.friends else {
            listTodayHighlight = nil
            return
        }
        listTodayHighlight = HepanTodayGlance.listHighlight(
            friends: friends,
            compareProvider: { _ in nil },
            lensProvider: { HepanLensPreferenceStore.shared.lens(for: $0) }
        )
    }

    private func qrImage(_ payload: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(payload.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        let context = CIContext()
        guard let cg = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}
