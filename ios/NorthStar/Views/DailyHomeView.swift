import SwiftUI
import SwiftData
import UserNotifications

/// Co-Star-style daily surface × 水墨 — unified 八字流日 + 紫微流日 (NS-32).
struct DailyHomeView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var activeProfileStore: ActiveProfileStore
    @EnvironmentObject private var navigation: AppNavigationStore
    @EnvironmentObject private var preferences: AppPreferencesStore
    /// NS-113 — day-bound Daily freshness (never paint yesterday’s lead as today).
    @EnvironmentObject private var localCalendarDay: LocalCalendarDayStore
    @Query private var profiles: [LocalUserProfile]

    /// NS-78 — morning ritual complete (local-day; no streak chrome).
    @State private var ritualComplete = MorningRitualStore.isComplete()
    @State private var identityVisible = false
    @State private var primaryInsightSeen = false
    @State private var appear = false
    @StateObject private var shareServiceHolder = ShareServiceHolder()
    /// NS-86 / NS-129 — post-value soft-ask (never on cold launch).
    @State private var showSoftAsk = false
    @State private var softAskMockTitle = NotificationSoftAskCopy.mockTitleFallbackZh
    @State private var softAskMockBody = ""
    @State private var softAskMode: NotificationPermissionGateway.SoftAskMode = .firstAllow
    /// NS-156 — post-Allow 「就這樣提醒你」 expectation confirm (≤1 / install).
    @State private var showPostAllowConfirm = false
    /// NS-109 — soft Sign in with Apple after first Daily value (try-before-account).
    @State private var showAuthSoftAsk = false
    @StateObject private var appleSignIn = AppleSignInCoordinator()
    /// NS-96 — one-time Home / Lock Screen widget install education.
    @State private var showWidgetEdu = false
    @State private var widgetEduIdentity: String?
    /// NS-97 — soft invite to enable NS-66 evening wind-down after 「今日已讀」.
    @State private var showEveningSoftEnable = false
    @State private var eveningSoftHour = PushCadenceSettings.eveningHour
    /// NS-104 — soft invite to try 合盤 after first Daily value (post-defer).
    @State private var showHepanSoftInvite = false
    /// NS-126 — optional 「接在…之後」 cue soft offer after first 「今日已讀」.
    @State private var showMorningStackCue = false
    /// NS-140 — optional 「昨夜所念」 soft offer after first 「今日已讀」.
    @State private var showMorningSeedSheet = false
    /// NS-140 — visible seed text for unread morning first-open (nil = no chrome).
    @State private var morningSeedText: String? = nil
    /// NS-145 — whether today’s 「今日一句」 is privately kept.
    @State private var dailyLineBookmarked = false
    /// NS-158 — soft 「今日落實」 item id for the bound ritual day (nil = none).
    @State private var dailyCarryItemId: String? = nil
    /// NS-158 — soft 「今日落實」 phrase snapshot for glance / mid-day crumb.
    @State private var dailyCarryPhrase: String? = nil
    /// NS-143 — soft 「稍後再看」 after open-from-push (hidden when ritual-done / already snoozed).
    @State private var showMorningSnoozeOffer = false
    /// NS-141 — 「醒神漸顯」 active Stage A session (unread first morning open).
    @State private var morningStagingActive = false
    /// NS-141 — Stage B revealed (tap or scroll); false keeps Stage A chrome only.
    @State private var morningStageBExpanded = false
    /// NS-141 — fire `morning_staged_open` once per staged session.
    @State private var morningStagedOpenFired = false
    /// NS-141 — optional ink settle opacity (1 immediately when Reduce Motion).
    @State private var morningInkSettled = true
    /// NS-141 — Stage A height for scroll-threshold expand.
    @State private var morningStageAHeight: CGFloat = 0
    /// NS-155 — soft 「接著剛才」 chip after same-day Stage B mid-ritual resume.
    @State private var showMorningMidResumeChip = false
    /// NS-155 — pending scroll restore (nil → Stage B top / no offset).
    @State private var morningResumeScrollY: Double? = nil
    /// NS-155 — fire `morning_mid_resume` once per resume appear.
    @State private var morningMidResumeAnalyticsFired = false
    /// NS-127 — consecutive-day soft bridge 「昨日已收 · 今日新氣」 (once per fresh day).
    @State private var showConsecutiveBridge = false
    /// NS-95 — 「這是什麼」 term explain sheet (finite; no auto-chain).
    @State private var activeTermExplain: DailyTermExplain?
    /// NS-135 — day-bound 「溫故 · 你學過」 candidate (at most one; never a stack).
    @State private var wenguCandidate: WenGuResurface.Candidate?
    /// NS-135 — finite 溫故 refresh sheet.
    @State private var showWenguSheet = false
    /// NS-135 — fire `wengu_shown` once per committed surface.
    @State private var wenguShownAnalyticsFired = false
    /// NS-98 — user tapped 「展開今日」 (session); reset on fresh Daily open without section.
    @State private var dailyExpandedFromGlance = false
    /// NS-98 — deep-link / notification forced a specific Daily section (skip glance).
    @State private var forcedSectionActive = false
    /// NS-98 — fire glance analytics once per collapsed presentation.
    @State private var glanceShownAnalyticsFired = false
    /// NS-111 — evening 「今晚已收」 complete for local night.
    @State private var eveningComplete = EveningCompleteStore.isComplete()
    /// NS-111 — user tapped 「再看一眼」 on the evening glance (session).
    @State private var eveningExpandedFromGlance = false
    /// NS-111 — fire evening glance analytics once per collapsed presentation.
    @State private var eveningGlanceAnalyticsFired = false
    /// NS-99 — fire first-viewport impression once per unread skim session.
    @State private var firstViewportImpressionFired = false
    /// NS-99 — wall-clock for `time_to_first_guidance_ms`.
    @State private var dailyAppearAt: Date?
    /// NS-112 — 「今日可做」 outcome for the local day (pending / chosen / skipped).
    @State private var microIntentOutcome = MorningMicroIntentStore.outcome()
    /// NS-130 — day-bound 「今天我關心」 override (nil = engine focus).
    @State private var focusLensOverrideID: String? = nil
    /// NS-131 — Stories 「附上今日氣象」 (off by default; meters/忌 stay hidden).
    @State private var storiesIncludeWeather = false
    /// NS-116 — optional post-「今日已讀」 soft upsell banner (never mid-ritual modal).
    @State private var showRitualSoftUpsell = false
    /// NS-116 — SoftPaywall only after complete soft-ask CTA or Premium depth tap.
    @State private var showRitualPaywall = false
    @State private var ritualPaywallHighlight: PremiumFeature = .fullTimelines
    @EnvironmentObject private var chartExploreHandoff: ChartExploreHandoffStore
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    /// NS-155 — persist scroll / phase when leaving mid-ritual.
    @Environment(\.scenePhase) private var scenePhase

    private var profile: LocalUserProfile? { activeProfileStore.resolve(from: profiles) }

    /// NS-98 — prefer calm 「已收到」 glance when ritual is complete for local day.
    private var prefersSameDayGlance: Bool {
        SameDayReopenGlance.shouldPresent(
            ritualComplete: ritualComplete,
            userExpanded: dailyExpandedFromGlance,
            forcedSectionDeepLink: forcedSectionActive
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground()
                if let profile {
                    let guidance = dailyGuidance(for: profile)
                    if prefersSameDayGlance {
                        sameDayGlanceContent(profile: profile, guidance: guidance)
                    } else {
                        ScrollViewReader { scrollProxy in
                        ScrollView(showsIndicators: false) {
                            // NS-99 — first viewport = brand + identity + 「今日一句」 skim;
                            // scores / 宜忌 / depth start below the fold.
                            // NS-141 — Stage A may hide depth until expand/scroll.
                            LazyVStack(alignment: .leading, spacing: 0) {
                                if ritualComplete && (dailyExpandedFromGlance || forcedSectionActive) {
                                    sameDayCollapseBar
                                        .padding(.bottom, 8)
                                }
                                // NS-155 — soft mid-ritual resume chip (never on completed days).
                                if showMorningMidResumeChip, !ritualComplete {
                                    MorningMidResumeChip(
                                        isPresented: $showMorningMidResumeChip,
                                        language: preferences.language,
                                        reduceMotion: accessibilityReduceMotion,
                                        onDismiss: { via in
                                            handleMorningMidResumeDismiss(via: via)
                                        }
                                    )
                                    .padding(.bottom, 8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                // NS-127 — one-breath consecutive bridge before today’s skim (not NS-98).
                                if showConsecutiveBridge, !prefersSameDayGlance {
                                    MorningConsecutiveBridgeView(
                                        isPresented: $showConsecutiveBridge,
                                        identityLine: dualIdentity(for: profile)?.summary,
                                        language: preferences.language,
                                        reduceMotion: accessibilityReduceMotion
                                    )
                                    .padding(.bottom, 4)
                                }
                                // NS-141 Stage A cluster — measured for scroll expand threshold.
                                VStack(alignment: .leading, spacing: 0) {
                                    topBar(profile, guidance: guidance)
                                    // NS-63 — reusable 日主·命宮 daypart greeting (Daily surface).
                                    IdentityGreetingView(
                                        model: IdentityGreetingModel.resolve(
                                            identity: dualIdentity(for: profile)
                                        ),
                                        animateOnAppear: false
                                    )
                                    .padding(.top, 18)
                                    .opacity(appear ? 1 : 0)
                                    .offset(y: appear ? 0 : 6)
                                    .accessibilityIdentifier("identityGreeting.surface.daily")
                                    .onAppear { identityVisible = true }
                                    .simultaneousGesture(
                                        DragGesture(minimumDistance: 12)
                                            .onChanged { _ in
                                                clearConsecutiveBridgeOnScroll()
                                            }
                                    )

                                    // NS-108 — confidence note when 時辰不詳 (日主-led day guidance still shown).
                                    if let honesty = BirthTimeConfidenceBannerModel.from(
                                        precisionRaw: profile.birthTimePrecision,
                                        showsRefineCTA: true
                                    ) {
                                        BirthTimeConfidenceBanner(
                                            model: honesty,
                                            onSoftRefine: {
                                                AnalyticsService.shared.trackOnboardingDingpanInviteTap(
                                                    source: "daily"
                                                )
                                                navigation.selectedTab = .profile
                                            }
                                        )
                                        .padding(.top, 14)
                                        .accessibilityIdentifier("daily.birthTime.confidence")
                                    }

                                    // NS-99 — MorningLead owns unread first-viewport hierarchy
                                    // (`hero` keeps NS-77 first-paint ordering contract).
                                    hero(guidance)
                                        .padding(.top, 28)
                                        .onAppear {
                                            primaryInsightSeen = !guidance.headline.isEmpty
                                        }

                                    // NS-141 — soft 「展開今日」 only while Stage A is locked.
                                    if morningStagingActive && !morningStageBExpanded {
                                        morningStageAExpandCluster
                                            .padding(.top, 20)
                                    }
                                }
                                .opacity(morningInkSettled ? 1 : 0)
                                .background(
                                    GeometryReader { geo in
                                        Color.clear
                                            .preference(
                                                key: MorningStageAHeightKey.self,
                                                value: geo.size.height
                                            )
                                            .onChange(of: geo.frame(in: .named("dailyScroll")).minY) { _, minY in
                                                handleMorningStageAScroll(
                                                    minY: minY,
                                                    height: geo.size.height
                                                )
                                            }
                                    }
                                )
                                .onPreferenceChange(MorningStageAHeightKey.self) { height in
                                    if height > 0 {
                                        morningStageAHeight = height
                                    }
                                }

                                // —— Below first fold (optional depth) ——
                                // NS-141 Stage B — scores / 宜忌 / depth after expand.
                                if !morningStagingActive || morningStageBExpanded {
                                    Color.clear
                                        .frame(height: 0)
                                        .id("morningStageBTop")
                                    depthBelowFold(profile: profile, guidance: guidance)
                                        .transition(.opacity)
                                }
                            }
                            .padding(.horizontal, 22)
                            .padding(.top, 12)
                        }
                        .coordinateSpace(name: "dailyScroll")
                        .onAppear {
                            restoreMorningMidResumeScroll(proxy: scrollProxy)
                        }
                        } // ScrollViewReader
                    }
                }
            }
            .navigationBarHidden(true)
            .onAppear {
                shareServiceHolder.bind(apiClient: environment.apiClient)
                dailyAppearAt = Date()
                firstViewportImpressionFired = false
                // Bridge same-day legacy check-in → NS-78 complete (no streak UI).
                if DailyCheckInStore.hasCheckedIn(), !MorningRitualStore.isComplete() {
                    _ = MorningRitualStore.markComplete(
                        condition: MorningRitualCompleteCondition(
                            identityVisible: true,
                            primaryInsightSeen: true,
                            usedCheckIn: true,
                            usedExplicitDone: false
                        )
                    )
                }
                ritualComplete = MorningRitualStore.isComplete()
                // NS-111 — refresh evening complete for local night (resets after midnight).
                eveningComplete = EveningCompleteStore.isComplete()
                eveningExpandedFromGlance = false
                eveningGlanceAnalyticsFired = false
                // NS-112 — refresh micro-intent outcome for local day (resets after midnight).
                microIntentOutcome = MorningMicroIntentStore.outcome()
                // NS-130 — refresh day-bound focus lens (new ritual date → engine default).
                refreshFocusLensOverride()
                // NS-135 — reset analytics latch; chip resolves when depth section appears.
                wenguShownAnalyticsFired = false
                wenguCandidate = nil
                // NS-140 — resolve optional 「昨夜所念」 for unread first-open.
                refreshMorningSeed()
                // NS-145 — sync private 「這句留下」 chrome for bound day.
                refreshDailyLineBookmark()
                // NS-158 — sync soft 「今日落實」 chrome for bound day.
                refreshDailyCarry()
                // NS-141 — evaluate 「醒神漸顯」 before other morning chrome.
                beginMorningStagedReveal()
                MorningRitualStore.markSessionStarted()
                applySameDayReopenRouting()
                // NS-127 — evaluate consecutive bridge *before* recording today’s open
                // so gap exclusivity still sees yesterday’s last_open when needed.
                considerConsecutiveBridge()
                // NS-50 — daily habit open (D7 / DAU retention signal).
                // NS-101 — when arriving from push, attach payload_source=jin_yi_ju.
                // NS-143 — offer matching in-app 「稍後再看」 after open-from-push.
                if let pushSource = PushPayloadBuilder.PendingOpen.consumePayloadSource() {
                    AnalyticsService.shared.trackDailyOpen(
                        source: "push",
                        payloadSource: pushSource
                    )
                    showMorningSnoozeOffer = MorningSnoozeStore.isAvailable()
                } else {
                    AnalyticsService.shared.trackDailyOpen(source: "tab")
                }
                // NS-65 — persist local day of daily_open for quiet-period detection.
                WelcomeBackPolicy.recordDailyOpen()
                // NS-114 — meaningful Daily open exits ignore cooldown (no backlog blast).
                let exitedCooldown = PushCooldownSettings.noteMeaningfulOpen(reason: .dailyOpen)
                if exitedCooldown {
                    AnalyticsService.shared.trackPushCooldownExited(reason: "daily_open")
                }
                // NS-153 — meaningful open exits reactivation quiet; reset counter; no backlog blast.
                let exitedReactivationQuiet = ReactivationQuietSettings.recordMeaningfulOpen(
                    reason: .dailyOpen
                )
                if exitedReactivationQuiet {
                    AnalyticsService.shared.trackReactivationQuietExited(reason: "daily_open")
                }
                // NS-100 — ritual-done (daily_open) cancels today's pending morning nudge.
                if let profile {
                    Task {
                        await DailyReminderScheduler.cancelTodaysMorningIfRitualDone(profile: profile)
                        await PushNotificationService.reportRitualDone(
                            apiClient: environment.apiClient,
                            accessToken: environment.authSessionStore.bearerToken,
                            signal: "daily_open"
                        )
                        if exitedCooldown {
                            await PushNotificationService.syncPushCooldown(
                                apiClient: environment.apiClient,
                                accessToken: environment.authSessionStore.bearerToken,
                                cooldownActive: false,
                                morningIgnoreStreak: 0,
                                signal: "daily_open"
                            )
                            // Resume at NS-87 clock once — no catch-up multi-push.
                            await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
                        }
                        if exitedReactivationQuiet {
                            await PushNotificationService.syncReactivationQuiet(
                                apiClient: environment.apiClient,
                                accessToken: environment.authSessionStore.bearerToken,
                                quietActive: false,
                                ignoreStreak: 0,
                                signal: "daily_open"
                            )
                        }
                    }
                }
                if let profile, profile.cachedNatalJSON == nil,
                   let natal = NatalBaZiCaster.cast(from: profile) {
                    NatalBaZiCaster.persist(natal, onto: profile)
                }
                // NS-62 / NS-110 / NS-113 — publish App Group payload for bound local day.
                if let profile {
                    publishBoundDayPayload(profile: profile)
                    // Consume widget `?day=` so cold/warm opens stay on Daily (NS-110).
                    // Explicit dated deep links still resolve for section routing; undated → today.
                    let explicitDay = navigation.consumePendingDailyDay()
                    _ = LocalCalendarDayStore.resolveDisplayDayKey(
                        explicitDeepLinkDay: explicitDay,
                        boundDay: localCalendarDay.boundDay
                    )
                }
                withAnimation(.easeOut(duration: 0.85)) { appear = true }
                // NS-86 — mark first guidance/identity value, then soft-ask (post-value).
                Task { await considerSoftAskAfterFirstValue() }
                // NS-109 → NS-96 / NS-97 — if 「今日已讀」 already done, maybe offer soft surfaces once.
                // Skip soft sheets while the NS-98 glance is the primary surface.
                if ritualComplete, !prefersSameDayGlance {
                    Task { await considerAuthSoftAsk(trigger: "ritual_already_complete") }
                }
            }
            .onChange(of: navigation.selectedTab) { _, tab in
                guard tab == .daily else { return }
                ritualComplete = MorningRitualStore.isComplete()
                eveningComplete = EveningCompleteStore.isComplete()
                microIntentOutcome = MorningMicroIntentStore.outcome()
                refreshFocusLensOverride()
                refreshDailyLineBookmark()
                refreshDailyCarry()
                applySameDayReopenRouting()
                considerConsecutiveBridge()
            }
            // NS-113 — new local day ⇒ unread morning path (no yesterday complete/glance/intent).
            .onChange(of: localCalendarDay.boundDay) { _, _ in
                applyDayRolloverRefresh()
            }
            // NS-155 — persist mid-ritual phase/scroll when backgrounding.
            .onChange(of: scenePhase) { _, phase in
                if phase == .background || phase == .inactive {
                    persistMorningMidResumeOnBackground()
                }
            }
            .sheet(isPresented: $showSoftAsk) {
                NotificationSoftAskSheet(
                    mockTitle: softAskMockTitle,
                    mockBody: softAskMockBody,
                    language: preferences.language,
                    reduceMotion: accessibilityReduceMotion,
                    mode: softAskMode,
                    onAllow: { Task { await handleSoftAskAllow() } },
                    onLater: { handleSoftAskLater() }
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showPostAllowConfirm) {
                NotificationPostAllowConfirmSheet(
                    language: preferences.language,
                    reduceMotion: accessibilityReduceMotion,
                    windowLabelZh: PushCadenceSettings.morningWindowLabelZh,
                    onGotIt: { handlePostAllowGotIt() },
                    onOpenPrefs: { handlePostAllowOpenPrefs() },
                    onDisableGuidance: { Task { await handlePostAllowDisableGuidance() } }
                )
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showAuthSoftAsk) {
                AuthSoftAskSheet(
                    language: preferences.language,
                    reduceMotion: accessibilityReduceMotion,
                    isSigningIn: appleSignIn.isSigningIn || environment.isAuthenticating,
                    onAccept: { Task { await handleAuthSoftAskAccept() } },
                    onLater: { handleAuthSoftAskLater() }
                )
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
                .interactiveDismissDisabled(appleSignIn.isSigningIn || environment.isAuthenticating)
            }
            .sheet(isPresented: $showWidgetEdu) {
                WidgetInstallEducationSheet(
                    identityLine: widgetEduIdentity,
                    language: preferences.language,
                    reduceMotion: accessibilityReduceMotion,
                    onDone: { handleWidgetEduDone() },
                    onLater: { handleWidgetEduLater() }
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showMorningStackCue) {
                MorningStackCueSheet(
                    language: preferences.language,
                    reduceMotion: accessibilityReduceMotion,
                    onSave: { handleMorningStackCueSave($0) },
                    onDismiss: { handleMorningStackCueDismiss() }
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showMorningSeedSheet) {
                MorningSeedSheet(
                    language: preferences.language,
                    reduceMotion: accessibilityReduceMotion,
                    onSave: { handleMorningSeedSheetSave($0) },
                    onDismiss: { handleMorningSeedSheetDismiss() }
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showHepanSoftInvite) {
                HepanSoftInviteSheet(
                    language: preferences.language,
                    reduceMotion: accessibilityReduceMotion,
                    onAccept: { handleHepanSoftInviteAccept() },
                    onDismiss: { handleHepanSoftInviteDismiss() }
                )
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showEveningSoftEnable) {
                EveningSoftEnableSheet(
                    language: preferences.language,
                    reduceMotion: accessibilityReduceMotion,
                    allowedHours: EveningWindDownLibrary.allowedEveningHours,
                    selectedHour: $eveningSoftHour,
                    onAccept: { Task { await handleEveningSoftAccept() } },
                    onDecline: { handleEveningSoftDecline() }
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .sheet(item: Binding(
                get: { activeTermExplain.map(DailyTermExplainSheetItem.init) },
                set: { newValue in
                    if newValue == nil, activeTermExplain != nil {
                        dismissTermExplainSheet()
                    }
                }
            )) { item in
                DailyTermExplainSheet(
                    explain: item.explain,
                    language: preferences.language,
                    onDismiss: { dismissTermExplainSheet() },
                    onLearnMore: {
                        routeTermExplainToExplore(item.explain)
                    }
                )
            }
            // NS-135 — finite 「溫故」 refresh (no push; return → Daily).
            .sheet(isPresented: $showWenguSheet) {
                if let candidate = wenguCandidate {
                    WenGuResurfaceSheet(
                        candidate: candidate,
                        language: preferences.language,
                        onReturnDaily: { handleWenguReturnDaily() },
                        onSeeTerms: { handleWenguSeeTerms(candidate) },
                        onMute: { handleWenguMute(candidate) }
                    )
                }
            }
            // NS-116 — SoftPaywall only via after-complete soft ask or Premium depth tap.
            .sheet(isPresented: $showRitualPaywall) {
                SoftPaywallView(highlight: ritualPaywallHighlight)
                    .environmentObject(environment.entitlementStore)
            }
        }
    }

    /// NS-86 / NS-129 — after identity + Stage-A guidance: provisional trial then soft-ask.
    @MainActor
    private func considerSoftAskAfterFirstValue() async {
        guard let profile else { return }
        // First-value gate: dual identity crumb and/or today's headline.
        let guidance = dailyGuidance(for: profile)
        let hasValue = !guidance.headline.isEmpty
            || dualIdentity(for: profile) != nil
        guard hasValue else { return }
        NotificationPermissionCoordinator.markFirstValueSeen()

        // Brief pause so soft-ask never races the first paint (Reduce Motion → shorter).
        let delayNs: UInt64 = accessibilityReduceMotion ? 300_000_000 : 900_000_000
        try? await Task.sleep(nanoseconds: delayNs)

        var status = await NotificationPermissionCoordinator.currentAuthorizationStatus()
        // NS-129 — prefer quiet provisional trial before interruptive Allow dialog.
        if status == .notDetermined {
            let provisionalGranted = await NotificationPermissionGateway.requestProvisionalIfEligible(
                osStatus: status
            )
            status = await NotificationPermissionCoordinator.currentAuthorizationStatus()
            AnalyticsService.shared.trackPushAuthStatus(
                NotificationPermissionGateway.authKind(from: status)
            )
            if provisionalGranted || status == .provisional {
                AnalyticsService.shared.trackPushProvisionalGranted()
                // Quiet trial: enable morning 「今日一句」 only (scheduler skips evening).
                DailyReminderScheduler.isEnabled = true
                await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
            }
        } else {
            AnalyticsService.shared.trackPushAuthStatus(
                NotificationPermissionGateway.authKind(from: status)
            )
        }

        // Denied / Turn Off → Settings recovery only (never soft-ask Allow).
        if NotificationPermissionCoordinator.shouldOfferSettingsRecovery(osStatus: status) {
            return
        }

        guard NotificationPermissionCoordinator.evaluate(osStatus: status) else { return }

        let mode = NotificationPermissionGateway.softAskMode(for: status)
        softAskMode = (mode == .upgradeFromProvisional) ? .upgradeFromProvisional : .firstAllow

        let identity = DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart),
            profile: profile
        )?.summary
        softAskMockTitle = NotificationSoftAskCopy.mockTitle(
            identity: identity,
            language: preferences.language
        )
        softAskMockBody = NotificationSoftAskCopy.mockBody(
            for: profile,
            cachedChart: environment.chart,
            language: preferences.language
        )
        // NS-141 — Stage A first paint stays free of promo / opt-in sheets.
        if morningStagingActive && !morningStageBExpanded {
            return
        }
        NotificationPermissionCoordinator.recordSoftAskShown()
        if softAskMode == .upgradeFromProvisional {
            AnalyticsService.shared.trackPushUpgradeSoftAskShown(
                autoShowCount: NotificationPermissionCoordinator.automaticShowCount()
            )
        } else {
            AnalyticsService.shared.trackSoftAskShown(
                autoShowCount: NotificationPermissionCoordinator.automaticShowCount()
            )
        }
        showSoftAsk = true
    }

    @MainActor
    private func handleSoftAskAllow() async {
        showSoftAsk = false
        let upgrading = softAskMode == .upgradeFromProvisional
        if upgrading {
            AnalyticsService.shared.trackPushUpgradeSoftAskAccepted()
        } else {
            AnalyticsService.shared.trackSoftAskAccepted()
        }
        // Soft-ask Yes is the only automatic path to non-provisional OS dialog (NS-93/129).
        let granted: Bool
        if upgrading {
            granted = await NotificationPermissionCoordinator.requestAlertUpgradeFromSoftAsk()
        } else {
            granted = await NotificationPermissionCoordinator.requestOSAuthorizationFromSoftAsk()
        }
        AnalyticsService.shared.trackOSPermissionResult(granted: granted)
        let after = await NotificationPermissionCoordinator.currentAuthorizationStatus()
        AnalyticsService.shared.trackPushAuthStatus(
            NotificationPermissionGateway.authKind(from: after)
        )
        if granted, let profile {
            DailyReminderScheduler.isEnabled = true
            // NS-156 — stamp firstGuidanceEligibleAt before schedule so Allow
            // never enqueues a same-morning catch-up / welcome blast.
            let eligible = PostAllowConfirm.stampFirstGuidanceEligibleAtIfNeeded()
            await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
            await PushNotificationService.enableRemotePush(
                apiClient: environment.apiClient,
                accessToken: environment.authSessionStore.bearerToken
            )
            await PushNotificationService.syncFirstGuidanceEligibleAt(
                apiClient: environment.apiClient,
                accessToken: environment.authSessionStore.bearerToken
            )
            presentPostAllowConfirmIfNeeded(
                osStatus: after,
                eligibleAt: eligible
            )
        }
        // NS-109 → NS-96 — after push soft-ask settles, maybe invite Apple sync.
        // Wait until post-Allow confirm finishes (or was skipped).
        if ritualComplete, !showPostAllowConfirm {
            Task { await considerAuthSoftAsk(trigger: "after_soft_ask") }
        }
    }

    /// NS-156 — show 「就這樣提醒你」 once when entering authorized (never on denied).
    @MainActor
    private func presentPostAllowConfirmIfNeeded(
        osStatus: UNAuthorizationStatus,
        eligibleAt: Date
    ) {
        guard PostAllowConfirm.shouldShow(osStatus: osStatus) else { return }
        PostAllowConfirm.markShown()
        let iana = UserLocalTime.storedIANA() ?? TimeZone.current.identifier
        let tz = TimeZone(identifier: iana) ?? .current
        let dayKey = UserLocalTime.ritualLocalDate(for: eligibleAt, timeZone: tz)
        AnalyticsService.shared.trackPushPostAllowConfirmShown(eligibleDayKey: dayKey)
        showPostAllowConfirm = true
    }

    @MainActor
    private func handlePostAllowGotIt() {
        showPostAllowConfirm = false
        AnalyticsService.shared.trackPushPostAllowConfirmDismissed()
        if ritualComplete {
            Task { await considerAuthSoftAsk(trigger: "after_soft_ask") }
        }
    }

    @MainActor
    private func handlePostAllowOpenPrefs() {
        showPostAllowConfirm = false
        AnalyticsService.shared.trackPushPostAllowConfirmOpenPrefs()
        navigation.selectedTab = .profile
        if ritualComplete {
            Task { await considerAuthSoftAsk(trigger: "after_soft_ask") }
        }
    }

    @MainActor
    private func handlePostAllowDisableGuidance() async {
        showPostAllowConfirm = false
        AnalyticsService.shared.trackPushPostAllowConfirmDisableGuidance()
        // 「先不要」 — morning category off; OS permission stays (NS-115).
        DailyReminderScheduler.disableMorningCategory()
        await PushNotificationService.disableRemotePush(
            apiClient: environment.apiClient,
            accessToken: environment.authSessionStore.bearerToken,
            reason: "post_allow_disable_guidance"
        )
        if ritualComplete {
            Task { await considerAuthSoftAsk(trigger: "after_soft_ask") }
        }
    }

    @MainActor
    private func handleSoftAskLater() {
        if softAskMode == .upgradeFromProvisional {
            AnalyticsService.shared.trackPushUpgradeSoftAskDeclined()
        } else {
            AnalyticsService.shared.trackSoftAskDeferred()
        }
        NotificationPermissionCoordinator.recordDeferred()
        showSoftAsk = false
        // Leave auth as-is — never invoke the OS dialog from Later.
        // OS authorization stays notDetermined / provisional — never invoke the OS dialog from Later.
        // NS-109 → NS-96 — after push soft-ask settles, maybe invite Apple sync.
        if ritualComplete {
            Task { await considerAuthSoftAsk(trigger: "after_soft_ask") }
        }
    }

    /// NS-109 — after 「今日已讀」, maybe present soft Sign in with Apple.
    ///
    /// Never mid-onboarding / mid-read; never if already signed in; never while
    /// other soft sheets are up. 「稍後」 sets `appleSoftAskDeferred` (no nag timer).
    /// Stagger: after NS-86, before NS-96 / NS-97 / NS-104.
    @MainActor
    private func considerAuthSoftAsk(trigger: String) async {
        guard !showSoftAsk, !showPostAllowConfirm, !showAuthSoftAsk, !showWidgetEdu, !showEveningSoftEnable, !showHepanSoftInvite else {
            return
        }
        let ritualDone = MorningRitualStore.isComplete() || ritualComplete
        guard ritualDone else { return }
        guard AuthSoftAsk.evaluate(
            ritualComplete: true,
            isSignedIn: environment.authSessionStore.isSignedIn
        ) else {
            await considerWidgetInstallEducation(trigger: trigger)
            return
        }

        let delayNs: UInt64 = accessibilityReduceMotion ? 350_000_000 : 900_000_000
        try? await Task.sleep(nanoseconds: delayNs)
        guard !showSoftAsk, !showPostAllowConfirm, !showAuthSoftAsk, !showWidgetEdu, !showEveningSoftEnable, !showHepanSoftInvite else {
            return
        }
        guard AuthSoftAsk.evaluate(
            ritualComplete: true,
            isSignedIn: environment.authSessionStore.isSignedIn
        ) else {
            await considerWidgetInstallEducation(trigger: trigger)
            return
        }

        AuthSoftAsk.recordPresented()
        AnalyticsService.shared.trackAuthSoftAskShown(trigger: trigger)
        showAuthSoftAsk = true
    }

    @MainActor
    private func handleAuthSoftAskAccept() async {
        AnalyticsService.shared.trackAuthSoftAskAccepted()
        do {
            let result = try await appleSignIn.signIn()
            let ok = await environment.signInWithApple(result)
            if ok {
                AuthSoftAsk.accept()
                showAuthSoftAsk = false
                if let profile {
                    await environment.syncChartIfPossible(for: profile)
                }
            } else {
                // Stay on sheet so guest can retry or tap 「稍後」 — never block Daily.
                return
            }
        } catch {
            // Cancel / failure: leave sheet up; user can 「稍後」 without blocking Home.
            return
        }
        Task { await considerWidgetInstallEducation(trigger: "after_auth_soft_ask") }
    }

    @MainActor
    private func handleAuthSoftAskLater() {
        AnalyticsService.shared.trackAuthSoftAskDeferred()
        AuthSoftAsk.deferAsk()
        showAuthSoftAsk = false
        // Never invoke OS notification dialog from this sheet.
        Task { await considerWidgetInstallEducation(trigger: "after_auth_soft_ask") }
    }

    /// NS-96 — after first Daily value (prefer 「今日已讀」), maybe present widget education.
    ///
    /// Never on cold launch before value; never while Pause; never when WidgetKit
    /// already lists an active 北辰 configuration. Skips while soft-ask is up.
    /// After skip/dismiss, may chain NS-97 evening soft-enable.
    @MainActor
    private func considerWidgetInstallEducation(trigger: String) async {
        guard !showSoftAsk, !showPostAllowConfirm, !showAuthSoftAsk, !showWidgetEdu, !showEveningSoftEnable, !showHepanSoftInvite else { return }
        guard let profile else { return }
        // Prefer NS-78 ritual complete as the Daily value moment.
        let ritualDone = MorningRitualStore.isComplete() || ritualComplete
        guard ritualDone else { return }

        // Brief pause so the sheet never races the first paint / soft-ask.
        let delayNs: UInt64 = accessibilityReduceMotion ? 400_000_000 : 1_100_000_000
        try? await Task.sleep(nanoseconds: delayNs)
        guard !showSoftAsk, !showPostAllowConfirm, !showAuthSoftAsk else { return }

        let hasWidget = await WidgetInstallEducation.fetchHasActiveWidget()
        // Optional later analytics — fire at most once when configuration detectable.
        if hasWidget, WidgetInstallEducation.markInstalledTracked() {
            AnalyticsService.shared.trackWidgetInstalled()
        }
        guard WidgetInstallEducation.evaluate(
            ritualComplete: true,
            isPaused: GuidancePauseSettings.isPaused,
            hasActiveWidget: hasWidget
        ) else {
            // NS-97 — widget edu skipped; still may offer evening soft-enable.
            await considerEveningSoftEnable(trigger: trigger)
            return
        }

        widgetEduIdentity = DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart),
            profile: profile
        )?.summary
        WidgetInstallEducation.markShown()
        AnalyticsService.shared.trackWidgetEduShown(trigger: trigger)
        showWidgetEdu = true
    }

    @MainActor
    private func handleWidgetEduDone() {
        AnalyticsService.shared.trackWidgetEduDone()
        WidgetInstallEducation.markCompleted()
        showWidgetEdu = false
        // NS-97 — after widget edu settles, maybe invite evening wind-down.
        Task { await considerEveningSoftEnable(trigger: "after_widget_edu") }
    }

    @MainActor
    private func handleWidgetEduLater() {
        AnalyticsService.shared.trackWidgetEduDismiss()
        WidgetInstallEducation.markCompleted()
        showWidgetEdu = false
        Task { await considerEveningSoftEnable(trigger: "after_widget_edu") }
    }

    /// NS-97 — after 「今日已讀」, maybe invite enabling NS-66 evening wind-down.
    ///
    /// Never mid-read; never if evening already ON; never while soft-ask / widget
    /// edu sheets are up. Does **not** call OS notification permission APIs.
    /// When skipped / settled, may chain NS-104 合盤 soft invite.
    @MainActor
    private func considerEveningSoftEnable(trigger: String) async {
        guard !showSoftAsk, !showPostAllowConfirm, !showAuthSoftAsk, !showWidgetEdu, !showEveningSoftEnable, !showHepanSoftInvite else { return }
        let ritualDone = MorningRitualStore.isComplete() || ritualComplete
        guard ritualDone else { return }
        guard EveningSoftEnable.evaluate(ritualComplete: true) else {
            await considerHepanSoftInvite(trigger: trigger)
            return
        }

        let delayNs: UInt64 = accessibilityReduceMotion ? 350_000_000 : 900_000_000
        try? await Task.sleep(nanoseconds: delayNs)
        guard !showSoftAsk, !showPostAllowConfirm, !showAuthSoftAsk, !showWidgetEdu, !showHepanSoftInvite else { return }
        guard EveningSoftEnable.evaluate(ritualComplete: true) else {
            await considerHepanSoftInvite(trigger: trigger)
            return
        }

        eveningSoftHour = PushCadenceSettings.eveningHour
        EveningSoftEnable.recordPresented()
        AnalyticsService.shared.trackEveningSoftEnableShown(trigger: trigger)
        showEveningSoftEnable = true
    }

    @MainActor
    private func handleEveningSoftAccept() async {
        let hour = eveningSoftHour
        EveningSoftEnable.accept(eveningHour: hour)
        AnalyticsService.shared.trackEveningSoftEnableAccept(eveningHour: hour)
        // NS-115 — soft-enable flips evening category ON once (still user-reversible).
        AnalyticsService.shared.trackPushCategoryToggled(
            category: .eveningWindDown,
            enabled: true
        )
        showEveningSoftEnable = false
        // Sync cadence prefs only — never request OS authorization here (NS-86/NS-61).
        await PushNotificationService.syncCadencePreferences(
            apiClient: environment.apiClient,
            accessToken: environment.authSessionStore.bearerToken
        )
        // Schedule evening even when morning category is off (NS-115 independence).
        if let profile {
            await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
        }
        // NS-104 — after evening soft settles, maybe offer 合盤 soft invite.
        Task { await considerHepanSoftInvite(trigger: "after_evening_soft") }
    }

    @MainActor
    private func handleEveningSoftDecline() {
        EveningSoftEnable.decline()
        AnalyticsService.shared.trackEveningSoftEnableDecline()
        showEveningSoftEnable = false
        Task { await considerHepanSoftInvite(trigger: "after_evening_soft") }
    }

    /// NS-104 — after first Daily value (prefer 「今日已讀」), maybe invite 合盤.
    ///
    /// Never mid-onboarding / mid-read; never if ≥1 accepted friendship; never
    /// while other soft sheets are up. 「邀請」 opens NS-90 composer — never
    /// Contacts permission.
    @MainActor
    private func considerHepanSoftInvite(trigger: String) async {
        guard !showSoftAsk, !showPostAllowConfirm, !showAuthSoftAsk, !showWidgetEdu, !showEveningSoftEnable, !showHepanSoftInvite else { return }
        let ritualDone = MorningRitualStore.isComplete() || ritualComplete
        guard ritualDone else { return }

        let acceptedCount = await fetchAcceptedFriendshipCount()
        guard HepanSoftInvite.evaluate(
            ritualComplete: true,
            acceptedFriendshipCount: acceptedCount
        ) else { return }

        let delayNs: UInt64 = accessibilityReduceMotion ? 350_000_000 : 900_000_000
        try? await Task.sleep(nanoseconds: delayNs)
        guard !showSoftAsk, !showPostAllowConfirm, !showAuthSoftAsk, !showWidgetEdu, !showEveningSoftEnable else { return }
        guard HepanSoftInvite.evaluate(
            ritualComplete: true,
            acceptedFriendshipCount: acceptedCount
        ) else {
            // Soft chain continues to NS-126 cue offer when 合盤 invite is skipped.
            await considerMorningStackCueOffer(trigger: "after_hepan_skip")
            return
        }

        HepanSoftInvite.recordPresented()
        AnalyticsService.shared.trackHepanSoftInviteShown(trigger: trigger)
        showHepanSoftInvite = true
    }

    @MainActor
    private func handleHepanSoftInviteAccept() {
        HepanSoftInvite.accept()
        AnalyticsService.shared.trackHepanSoftInviteAccept()
        showHepanSoftInvite = false
        // Hand off to NS-90 invite composer on 合盤 tab — no Contacts ask.
        navigation.openHepanInviteComposer()
        Task { await considerMorningStackCueOffer(trigger: "after_hepan_soft") }
    }

    @MainActor
    private func handleHepanSoftInviteDismiss() {
        HepanSoftInvite.dismiss()
        AnalyticsService.shared.trackHepanSoftInviteDismiss()
        showHepanSoftInvite = false
        Task { await considerMorningStackCueOffer(trigger: "after_hepan_soft") }
    }

    /// NS-126 — one-time soft cue offer after ≥1 「今日已讀」; never mid-onboarding.
    @MainActor
    private func considerMorningStackCueOffer(trigger: String) async {
        guard !showSoftAsk, !showPostAllowConfirm, !showAuthSoftAsk, !showWidgetEdu,
              !showEveningSoftEnable, !showHepanSoftInvite,
              !showMorningStackCue, !showMorningSeedSheet else {
            return
        }
        let ritualDone = MorningRitualStore.isComplete() || ritualComplete
        guard MorningStackCue.evaluateOffer(ritualCompleteToday: ritualDone) else {
            // Cue path sealed/unset — still allow NS-140 seed soft offer.
            await considerMorningSeedOffer(trigger: trigger)
            return
        }

        let delayNs: UInt64 = accessibilityReduceMotion ? 350_000_000 : 900_000_000
        try? await Task.sleep(nanoseconds: delayNs)
        guard !showSoftAsk, !showPostAllowConfirm, !showAuthSoftAsk, !showWidgetEdu,
              !showEveningSoftEnable, !showHepanSoftInvite,
              !showMorningStackCue, !showMorningSeedSheet else {
            return
        }
        guard MorningStackCue.evaluateOffer(ritualCompleteToday: ritualDone) else {
            await considerMorningSeedOffer(trigger: trigger)
            return
        }

        MorningStackCue.markOfferShown()
        showMorningStackCue = true
        _ = trigger // reserved for future analytics dimension
    }

    @MainActor
    private func handleMorningStackCueSave(_ stem: String) {
        _ = MorningStackCue.set(stem)
        AnalyticsService.shared.trackMorningCueSet(cue: stem, surface: "soft_sheet")
        showMorningStackCue = false
        Task { await considerMorningSeedOffer(trigger: "after_cue_set") }
    }

    @MainActor
    private func handleMorningStackCueDismiss() {
        MorningStackCue.dismissOffer()
        showMorningStackCue = false
        Task { await considerMorningSeedOffer(trigger: "after_cue_dismiss") }
    }

    /// NS-140 — one-time soft 「昨夜所念」 offer after first 「今日已讀」.
    @MainActor
    private func considerMorningSeedOffer(trigger: String) async {
        guard !showSoftAsk, !showPostAllowConfirm, !showAuthSoftAsk, !showWidgetEdu,
              !showEveningSoftEnable, !showHepanSoftInvite,
              !showMorningStackCue, !showMorningSeedSheet else {
            return
        }
        let ritualDone = MorningRitualStore.isComplete() || ritualComplete
        guard MorningSeed.evaluateOffer(ritualCompleteToday: ritualDone) else { return }

        let delayNs: UInt64 = accessibilityReduceMotion ? 350_000_000 : 900_000_000
        try? await Task.sleep(nanoseconds: delayNs)
        guard !showSoftAsk, !showPostAllowConfirm, !showAuthSoftAsk, !showWidgetEdu,
              !showEveningSoftEnable, !showHepanSoftInvite,
              !showMorningStackCue, !showMorningSeedSheet else {
            return
        }
        guard MorningSeed.evaluateOffer(ritualCompleteToday: ritualDone) else { return }

        MorningSeed.markOfferShown()
        showMorningSeedSheet = true
        _ = trigger
    }

    @MainActor
    private func handleMorningSeedSheetSave(_ text: String) {
        _ = MorningSeed.setForTomorrow(text, language: preferences.language)
        AnalyticsService.shared.trackMorningSeedSet(text: text, surface: "soft_sheet")
        showMorningSeedSheet = false
        refreshMorningSeed()
    }

    @MainActor
    private func handleMorningSeedSheetDismiss() {
        MorningSeed.dismissOffer()
        showMorningSeedSheet = false
    }

    /// NS-140 — evening card parks seed for tomorrow.
    private func handleEveningMorningSeedSet(_ text: String) {
        _ = MorningSeed.setForTomorrow(text, language: preferences.language)
        AnalyticsService.shared.trackMorningSeedSet(text: text, surface: "evening")
        // Seal soft offer — user already has a path via evening.
        MorningSeed.markOfferShown()
        MorningSeed.markEverCompleted()
    }

    /// NS-140 — resolve visible seed for unread first-open (zero chrome when unset).
    private func refreshMorningSeed() {
        let day = localCalendarDay.boundDay
        let done = MorningRitualStore.isComplete(dayKey: day) || ritualComplete
        morningSeedText = MorningSeed.visibleText(today: day, ritualComplete: done)
    }

    /// NS-145 — sync bookmark chrome with day-keyed private keep.
    private func refreshDailyLineBookmark() {
        let day = localCalendarDay.boundDay
        DailyLineBookmark.purgeIfRolledOver(today: day)
        dailyLineBookmarked = DailyLineBookmark.isBookmarked(today: day)
    }

    /// NS-145 — toggle private keep of today’s lead snapshot.
    private func handleDailyLineBookmarkToggle(lead: String, dayKey: String) {
        let nowKept = DailyLineBookmark.toggle(lead: lead, dayKey: dayKey)
        dailyLineBookmarked = nowKept
        if nowKept {
            AnalyticsService.shared.trackDailyLineBookmarkSet(line: lead, dayKey: dayKey)
        } else {
            AnalyticsService.shared.trackDailyLineBookmarkCleared(dayKey: dayKey)
        }
    }

    /// NS-145 — one calm glance impression of the kept line.
    private func handleDailyLineBookmarkReshown(dayKey: String) {
        guard DailyLineBookmark.shouldReshowOnGlance(today: dayKey) else { return }
        guard let line = DailyLineBookmark.keptLine(today: dayKey) else { return }
        DailyLineBookmark.markReshown(today: dayKey)
        AnalyticsService.shared.trackDailyLineBookmarkReshown(line: line, dayKey: dayKey)
    }

    /// NS-158 — sync soft day-carry chrome with day-keyed store.
    private func refreshDailyCarry() {
        let day = localCalendarDay.boundDay
        DailyCarry.purgeIfRolledOver(today: day)
        if let carry = DailyCarry.load(today: day) {
            dailyCarryItemId = carry.itemId
            dailyCarryPhrase = carry.phraseZh
        } else {
            dailyCarryItemId = nil
            dailyCarryPhrase = nil
        }
    }

    /// NS-158 — set soft 「今日落實」 from one 「可選」 (replaces any same-day pick).
    private func handleDailyCarrySet(item: DailyAgencyOptionItem, dayKey: String) {
        guard item.column == .choose else { return }
        guard let carry = DailyCarry.set(item: item, dayKey: dayKey) else { return }
        dailyCarryItemId = carry.itemId
        dailyCarryPhrase = carry.phraseZh
        AnalyticsService.shared.trackDailyCarrySet(itemId: carry.itemId, dayKey: dayKey)
    }

    /// NS-158 — clear soft day-carry with 「先不帶」 (no guilt sheet).
    private func handleDailyCarryClear(dayKey: String, surface: String = "daily") {
        DailyCarry.clear()
        dailyCarryItemId = nil
        dailyCarryPhrase = nil
        AnalyticsService.shared.trackDailyCarryCleared(dayKey: dayKey, surface: surface)
    }

    /// NS-158 — one calm glance impression of today’s carry.
    private func handleDailyCarryGlanceShown(dayKey: String, surface: String = "glance") {
        guard DailyCarry.shouldShowGlance(today: dayKey) else { return }
        guard let carry = DailyCarry.load(today: dayKey) else { return }
        DailyCarry.markGlanceShown(today: dayKey)
        AnalyticsService.shared.trackDailyCarryGlanceShown(
            itemId: carry.itemId,
            dayKey: dayKey,
            surface: surface
        )
    }

    /// NS-141 / NS-155 — gate 「醒神漸顯」 and same-morning mid-ritual resume.
    private func beginMorningStagedReveal() {
        let day = localCalendarDay.boundDay
        let done = MorningRitualStore.isComplete(dayKey: day) || ritualComplete
        let hour = MorningRevealCoordinator.localHour()
        let inWindow = MorningRevealCoordinator.isInMorningWindow(hour: hour)
        let stagingOn = MorningRevealCoordinator.isEnabled()
        let opened = MorningRevealCoordinator.hasOpenedToday(dayKey: day)

        let decision = MorningMidResume.resolveAppear(
            dayKey: day,
            ritualComplete: done,
            stagingEnabled: stagingOn,
            inMorningWindow: inWindow,
            hasOpenedToday: opened
        )

        showMorningMidResumeChip = false
        morningResumeScrollY = nil
        morningMidResumeAnalyticsFired = false
        morningStagedOpenFired = false

        switch decision {
        case .completed:
            morningStagingActive = false
            morningStageBExpanded = true
            morningInkSettled = true
            MorningRevealCoordinator.markOpened(dayKey: day)

        case .resumeStageB(let scrollY):
            // Restore Stage B without Stage A settle replay.
            morningStagingActive = true
            morningStageBExpanded = true
            morningInkSettled = true
            morningResumeScrollY = scrollY
            MorningRevealCoordinator.markOpened(dayKey: day)
            MorningRevealCoordinator.markExpanded(dayKey: day)
            if MorningMidResume.shouldShowResumeChip(
                decision: decision,
                ritualComplete: done,
                dayKey: day
            ) {
                showMorningMidResumeChip = true
                if !morningMidResumeAnalyticsFired {
                    morningMidResumeAnalyticsFired = true
                    AnalyticsService.shared.trackMorningMidResume(
                        dayKey: day,
                        hasScroll: scrollY != nil
                    )
                }
            }

        case .resumeStageA:
            // Only Stage A was seen — stay Stage A; no chip; no settle replay.
            morningStagingActive = true
            morningStageBExpanded = false
            morningInkSettled = true
            MorningRevealCoordinator.markOpened(dayKey: day)
            MorningMidResume.save(dayKey: day, phase: .stageA)

        case .firstStageA:
            // Consume first-open latch via NS-141 beginSession.
            let stage = MorningRevealCoordinator.beginSession(
                ritualComplete: done,
                hour: hour,
                dayKey: day
            )
            morningStagingActive = stage
            morningStageBExpanded = !stage
            if stage {
                MorningMidResume.save(dayKey: day, phase: .stageA)
                let settle = MorningRevealCoordinator.inkSettleDuration(
                    reduceMotion: accessibilityReduceMotion
                )
                if settle <= 0 {
                    morningInkSettled = true
                } else {
                    morningInkSettled = false
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: UInt64(settle * 1_000_000_000))
                        withAnimation(accessibilityReduceMotion ? nil : .easeOut(duration: 0.35)) {
                            morningInkSettled = true
                        }
                    }
                }
                if !morningStagedOpenFired {
                    morningStagedOpenFired = true
                    AnalyticsService.shared.trackMorningStagedOpen(dayKey: day)
                }
            } else {
                // Expanded earlier today via legacy latch → treat as Stage B resume.
                morningInkSettled = true
                if MorningRevealCoordinator.hasExpandedToday(dayKey: day) {
                    MorningMidResume.save(dayKey: day, phase: .stageB)
                    morningStagingActive = true
                    morningStageBExpanded = true
                    showMorningMidResumeChip = true
                    if !morningMidResumeAnalyticsFired {
                        morningMidResumeAnalyticsFired = true
                        AnalyticsService.shared.trackMorningMidResume(
                            dayKey: day,
                            hasScroll: false
                        )
                    }
                }
            }

        case .fullLayout:
            MorningRevealCoordinator.markOpened(dayKey: day)
            morningStagingActive = false
            morningStageBExpanded = true
            morningInkSettled = true
        }
    }

    /// NS-155 — restore Stage B scroll (or top) after mid-ritual resume.
    private func restoreMorningMidResumeScroll(proxy: ScrollViewProxy) {
        guard morningStageBExpanded, !ritualComplete else { return }
        // Always land at Stage B top when resuming depth; optional scrollY is persisted
        // for contracts / future fine restore (LazyVStack lacks stable point offset).
        if morningResumeScrollY != nil || showMorningMidResumeChip {
            DispatchQueue.main.async {
                proxy.scrollTo("morningStageBTop", anchor: .top)
            }
        }
    }

    /// NS-155 — chip dismiss (tap or auto-fade); no content payloads.
    private func handleMorningMidResumeDismiss(via: String) {
        let day = localCalendarDay.boundDay
        MorningMidResume.markChipDismissed(dayKey: day)
        showMorningMidResumeChip = false
        AnalyticsService.shared.trackMorningMidResumeDismiss(dayKey: day, via: via)
    }

    /// NS-155 — persist scroll/phase when backgrounding mid-ritual.
    private func persistMorningMidResumeOnBackground() {
        let day = localCalendarDay.boundDay
        guard !MorningRitualStore.isComplete(dayKey: day), !ritualComplete else {
            MorningMidResume.save(dayKey: day, phase: .complete)
            return
        }
        if morningStageBExpanded || MorningRevealCoordinator.hasExpandedToday(dayKey: day) {
            let scroll = morningResumeScrollY ?? Double(max(0, morningStageAHeight))
            MorningMidResume.save(dayKey: day, phase: .stageB, scrollY: scroll)
        } else if morningStagingActive {
            MorningMidResume.save(dayKey: day, phase: .stageA)
        }
    }

    /// NS-141 / NS-154 Stage A CTA cluster — primary 「今天先到這」, secondary 「展開今日」.
    ///
    /// Ink-wash rectangle controls (not casino pills). No progress bar / streak.
    private var morningStageAExpandCluster: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(MorningRevealCoordinator.Copy.softClusterHint(language: preferences.language))
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("morningReveal.stageA.hint")

            // NS-154 — calm primary early close (Stage-A-sufficient).
            Button {
                performMorningEarlyClose()
            } label: {
                Text(MorningRevealCoordinator.Copy.earlyCloseCTA(language: preferences.language))
                    .font(NorthStarType.body(15, weight: .medium))
                    .foregroundStyle(Color.northStarInk)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.northStarParchment.opacity(0.92))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("morningReveal.stageA.earlyClose")
            .accessibilityLabel(MorningEarlyClose.Copy.earlyCloseEn)

            Button {
                expandMorningStageB(via: .tap)
            } label: {
                Text(MorningRevealCoordinator.Copy.expandCTA(language: preferences.language))
                    .font(NorthStarType.body(15, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .overlay(
                        Rectangle()
                            .stroke(Color.northStarGold.opacity(0.45), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("morningReveal.stageA.expand")
            .accessibilityLabel(MorningRevealCoordinator.Copy.expandEn)
        }
        .accessibilityIdentifier("morningReveal.stageA.cluster")
    }

    private enum MorningStageBVia {
        case tap
        case scroll
    }

    /// Expand Stage B once; records day latch + analytics.
    private func expandMorningStageB(via: MorningStageBVia) {
        guard morningStagingActive, !morningStageBExpanded else { return }
        let day = localCalendarDay.boundDay
        MorningRevealCoordinator.markExpanded(dayKey: day)
        // NS-155 — persist Stage B mid-ritual phase (+ scroll threshold proxy).
        let scrollProxy = Double(max(0, morningStageAHeight) * Double(MorningRevealCoordinator.scrollExpandFraction))
        MorningMidResume.save(dayKey: day, phase: .stageB, scrollY: scrollProxy)
        showMorningMidResumeChip = false
        withAnimation(accessibilityReduceMotion ? nil : .easeInOut(duration: 0.35)) {
            morningStageBExpanded = true
        }
        switch via {
        case .tap:
            AnalyticsService.shared.trackMorningStageBExpand(dayKey: day)
        case .scroll:
            AnalyticsService.shared.trackMorningStageBScroll(dayKey: day)
        }
        // NS-154 — if already early-closed (edge: expand then complete race), latch once.
        trackEarlyCloseThenExpandIfNeeded(dayKey: day, via: via == .tap ? "stage_b_tap" : "stage_b_scroll")
    }

    /// Scroll ~50% past Stage A → Stage B (NS-141).
    private func handleMorningStageAScroll(minY: CGFloat, height: CGFloat) {
        guard morningStagingActive, !morningStageBExpanded else { return }
        let h = max(height, morningStageAHeight)
        guard h > 0 else { return }
        // When Stage A top leaves the viewport, minY becomes negative.
        let scrolledAway = max(0, -minY) / h
        if MorningRevealCoordinator.shouldExpandFromScroll(scrolledAwayFraction: scrolledAway) {
            expandMorningStageB(via: .scroll)
        }
    }

    private func handleMorningSeedShown(text: String, dayKey: String) {
        AnalyticsService.shared.trackMorningSeedShown(
            lengthBucket: MorningSeed.lengthBucket(text)
        )
        MorningSeed.markShown(today: dayKey)
        // Keep painted text for this session until dismiss; storage already cleared.
    }

    private func handleMorningSeedDismiss(text: String, dayKey: String) {
        AnalyticsService.shared.trackMorningSeedDismissed(
            lengthBucket: MorningSeed.lengthBucket(text)
        )
        MorningSeed.dismiss(today: dayKey)
        morningSeedText = nil
    }

    /// NS-143 — in-app 「稍後再看」 (same path as notification action).
    @MainActor
    private func handleMorningSnoozeFromDaily() {
        guard showMorningSnoozeOffer, !ritualComplete else {
            showMorningSnoozeOffer = false
            return
        }
        guard MorningSnoozeStore.isAvailable() else {
            showMorningSnoozeOffer = false
            return
        }
        let profileSnapshot = profile
        showMorningSnoozeOffer = false
        Task {
            _ = await DailyReminderScheduler.snoozeMorningOnce(
                profile: profileSnapshot,
                analyticsSurface: "daily_banner"
            )
        }
    }

    /// Lightweight friendship count for NS-104 gating (0 on guest / error).
    @MainActor
    private func fetchAcceptedFriendshipCount() async -> Int {
        guard let token = environment.authSessionStore.bearerToken else { return 0 }
        do {
            let bundle = try await environment.apiClient.fetchFriends(accessToken: token)
            return bundle.friends.count
        } catch {
            return 0
        }
    }

    private func topBar(_ profile: LocalUserProfile, guidance: DailyGuidance) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Brand.appName)
                    .font(NorthStarType.display(34))
                    .foregroundStyle(Color.northStarParchment)
                Text(todayLabel)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                    .tracking(1.2)
            }
            Spacer()
            Text(identityChip(profile, guidance: guidance))
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold)
                .multilineTextAlignment(.trailing)
                .opacity(appear ? 1 : 0)
        }
    }

    /// NS-113 — guidance for the currently bound local calendar day.
    private func guidanceDate() -> Date {
        LocalCalendarDayStore.date(fromDayKey: localCalendarDay.boundDay) ?? .now
    }

    private func dailyGuidance(for profile: LocalUserProfile) -> DailyGuidance {
        DailyGuidanceLibrary.guidance(
            for: guidanceDate(),
            profile: profile,
            cachedChart: environment.chart
        )
    }

    /// NS-113 — after midnight / foreground rollover, reset session ritual UI to unread today.
    private func applyDayRolloverRefresh() {
        // NS-155 — resume is day-keyed; new bound day won't load yesterday’s phase.
        // Clear any stale latch for the new day and drop chip chrome with freshness.
        MorningMidResume.clear(dayKey: localCalendarDay.boundDay)
        showMorningMidResumeChip = false
        morningResumeScrollY = nil
        morningMidResumeAnalyticsFired = false
        ritualComplete = MorningRitualStore.isComplete()
        eveningComplete = EveningCompleteStore.isComplete()
        microIntentOutcome = MorningMicroIntentStore.outcome()
        // NS-130 — new ritual day key drops yesterday’s lens override.
        refreshFocusLensOverride()
        dailyExpandedFromGlance = false
        showConsecutiveBridge = false
        if navigation.pendingDailySection == nil {
            forcedSectionActive = false
        }
        glanceShownAnalyticsFired = false
        firstViewportImpressionFired = false
        eveningExpandedFromGlance = false
        eveningGlanceAnalyticsFired = false
        // NS-116 — never carry yesterday’s soft upsell / paywall into a new day.
        showRitualSoftUpsell = false
        showRitualPaywall = false
        dailyAppearAt = Date()
        refreshMorningSeed()
        refreshDailyLineBookmark()
        refreshDailyCarry()
        // NS-141 / NS-155 — new local day may re-qualify for Stage A (resume cleared).
        beginMorningStagedReveal()
        MorningRitualStore.markSessionStarted()
        applySameDayReopenRouting()
        considerConsecutiveBridge()
        if let profile {
            publishBoundDayPayload(profile: profile)
        }
    }

    /// NS-127 — soft 「昨日已收 · 今日新氣」 when yesterday completed and today is fresh.
    private func considerConsecutiveBridge() {
        // NS-98 owns same-day re-open after complete.
        guard !prefersSameDayGlance else {
            showConsecutiveBridge = false
            return
        }
        let todayKey = localCalendarDay.boundDay
        let pendingPause = GuidancePauseSettings.showPauseResume
        let should = MorningConsecutiveBridge.evaluate(
            pendingPauseWelcome: pendingPause
        )
        guard should else {
            showConsecutiveBridge = false
            return
        }
        MorningConsecutiveBridge.markShown(forDay: todayKey)
        showConsecutiveBridge = true
        AnalyticsService.shared.trackMorningConsecutiveBridgeShown(dayKey: todayKey)
    }

    /// NS-127 — first intentional scroll into today’s content clears the bridge.
    private func clearConsecutiveBridgeOnScroll() {
        guard showConsecutiveBridge else { return }
        showConsecutiveBridge = false
    }

    /// Publish App Group + glance cache for the bound day; clear rollover skeleton when ready.
    private func publishBoundDayPayload(profile: LocalUserProfile) {
        let guidance = dailyGuidance(for: profile)
        let dayKey = localCalendarDay.boundDay
        // Never paint yesterday’s takeaway under today’s chrome.
        if !guidance.headline.isEmpty,
           !LocalCalendarDayStore.isStaleLead(boundDay: dayKey, leadDayKey: dayKey) {
            SameDayReopenGlance.cacheTakeaway(guidance.headline, dayKey: dayKey)
            localCalendarDay.markTodayPayloadReady()
        }
        WidgetDailyPublisher.publish(
            guidance: guidance,
            identity: identityChip(profile, guidance: guidance),
            isPremium: environment.entitlementStore.isPremium,
            isRead: MorningRitualStore.isComplete() || ritualComplete
        )
    }

    /// NS-99 — first-viewport 「今日一句」 + dual peek + soft 「今日已讀」.
    ///
    /// Named `hero` so cold-open first-paint (NS-77) still finds identity above hero.
    private func hero(_ guidance: DailyGuidance) -> some View {
        let ziwei = ziweiPeekLine(guidance)
        let resolved = MorningLead.resolve(
            guidance: guidance,
            ziweiClause: ziwei,
            language: preferences.language
        )
        // NS-113 — calm skeleton while rebinding until today’s lead is ready (NS-99).
        let forceSkeleton = localCalendarDay.isAwaitingTodayPayload && resolved.lead.isEmpty
        let content = MorningLead.Content(
            lead: forceSkeleton ? "" : resolved.lead,
            supporting: resolved.supporting,
            baziClause: resolved.baziClause,
            ziweiClause: resolved.ziweiClause,
            isDualAware: resolved.isDualAware,
            isSkeleton: forceSkeleton || resolved.isSkeleton
        )
        let skimReady = identityVisible && !content.lead.isEmpty && !content.isSkeleton
        let microCandidate = MorningMicroIntentPicker.resolve(from: guidance)
        let day = localCalendarDay.boundDay
        // NS-141 Stage A — dual peek + micro-intent wait for Stage B.
        let stageBReady = !morningStagingActive || morningStageBExpanded
        let showMicro = stageBReady && MorningMicroIntentStore.shouldPresent(
            ritualComplete: ritualComplete,
            candidate: microCandidate,
            dayKey: day
        )
        return VStack(alignment: .leading, spacing: 16) {
            // Unmarked prose stays readable without taps (NS-95); styles the skim lead.
            if content.isSkeleton || guidance.headline.isEmpty {
                EmptyView()
            } else {
                Text(guidance.headline)
                    .font(NorthStarType.display(34))
                    .foregroundStyle(Color.northStarParchment)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("daily.insight.headline")
                    .accessibilityAddTraits(.isHeader)

                // NS-145 — private 「這句留下」 near lead; does not block first paint.
                if !guidance.headline.isEmpty {
                    DailyLineBookmarkControl(
                        isBookmarked: dailyLineBookmarked,
                        language: preferences.language,
                        onToggle: {
                            handleDailyLineBookmarkToggle(lead: guidance.headline, dayKey: day)
                        }
                    )
                    .padding(.top, 2)
                    .accessibilityIdentifier("dailyLineBookmark.surface.hero")
                }
            }
            MorningLeadView(
                content: content,
                language: preferences.language,
                canMarkDone: skimReady || !guidance.headline.isEmpty,
                ritualComplete: ritualComplete,
                reduceMotion: accessibilityReduceMotion,
                showsLead: false,
                showsDualPeek: stageBReady,
                // NS-154 — Stage A uses 「今天先到這」 as primary; hide 「今日已讀」 until Stage B / full layout.
                showsMarkDone: stageBReady,
                microIntent: microCandidate,
                microIntentOutcome: microIntentOutcome,
                showsMicroIntent: showMicro,
                onMicroIntentShown: { handleMicroIntentShown(dayKey: day) },
                onMicroIntentChoose: {
                    handleMicroIntentChoose(candidate: microCandidate, dayKey: day)
                },
                onMicroIntentSkip: { handleMicroIntentSkip(dayKey: day, via: "skip_cta") },
                onDualPeek: {
                    AnalyticsService.shared.trackDualPeekTap(source: "morning_lead")
                },
                onMarkDone: { performMorningRitualComplete(usedExplicitDone: true) },
                onLeadAppeared: { _ in
                    handleMorningLeadAppeared(content: content)
                }
            )

            // NS-140 — 「昨夜所念」 secondary calm line (only when seed present).
            if let seed = morningSeedText, !seed.isEmpty {
                MorningSeedBanner(
                    text: seed,
                    language: preferences.language,
                    onAppearShown: { handleMorningSeedShown(text: seed, dayKey: day) },
                    onDismiss: { handleMorningSeedDismiss(text: seed, dayKey: day) }
                )
                .padding(.top, 4)
                .accessibilityIdentifier("morningSeed.surface.daily")
            }

            // NS-143 — in-app 「稍後再看」 after open-from-push (agency defer).
            if showMorningSnoozeOffer, !ritualComplete {
                MorningSnoozeBanner(
                    language: preferences.language,
                    onSnooze: { handleMorningSnoozeFromDaily() }
                )
                .padding(.top, 8)
            }
        }
        .accessibilityIdentifier("morningLead.hero")
        .onAppear {
            if !content.isSkeleton, !content.lead.isEmpty {
                localCalendarDay.markTodayPayloadReady()
            }
        }
    }

    /// Depth stack below first fold — provenance, body, chips, scores, 宜忌, ritual done banner.
    @ViewBuilder
    private func depthBelowFold(profile: LocalUserProfile, guidance: DailyGuidance) -> some View {
        // NS-135 — at most one 「溫故 · 你學過」 under 「今日一句」 (never a stack).
        wenguSection(guidance)
            .padding(.top, 20)

        // NS-102 — 「何以如此」 dual provenance (collapsed; preserves NS-99 skim).
        provenanceSection(guidance)
            .padding(.top, 28)
            .accessibilityIdentifier("morningLead.depthBelowFold")

        // NS-117 — 「兩種天氣」 soft dual-lens (only when payload marks soft; below lead).
        softDivergenceSection(guidance)
            .padding(.top, 24)

        // Longer body + focus + NS-95 chips (jargon depth, not hero).
        insightDepth(guidance)
            .padding(.top, 32)

        ziweiTransit(guidance)
            .padding(.top, 24)

        // NS-64 — finite 「今日一識」 micro-lesson (干支 / 流日星).
        dailyLessonSection(guidance)
            .padding(.top, 28)

        // NS-66 / NS-111 — optional evening wind-down (Profile toggle, default OFF).
        if PushCadenceSettings.eveningWindDownEnabled {
            eveningWindDownSection(guidance, profile: profile)
                .padding(.top, 28)
        }

        // NS-130 — 「今天我關心」 day lens (near weather; never in NS-99 hero).
        focusLensPicker(guidance)
            .padding(.top, 36)

        // NS-144 — 「難日天氣」 composition when hard; soft days omit entirely.
        hardDaySection(guidance)
            .padding(.top, 28)

        // NS-88 — scores as weather / agency (not casino meters) — below fold.
        weatherScores(guidance)
            .padding(.top, 16)

        // NS-89 — 宜忌 agency options — below fold (忌 → 「緩一緩」 only).
        yiJi(guidance)
            .padding(.top, 32)

        shareSection(profile, guidance: guidance)
            .padding(.top, 28)

        // NS-78 — done banner / scroll-path complete (lead owns unread CTA).
        morningRitualCompleteSection(guidance)
            .padding(.top, 36)

        // NS-116 — optional dismissible soft upsell *after* 「今日已讀」 (never mid-ritual).
        if showRitualSoftUpsell {
            DailyRitualSoftUpsellBanner(
                language: preferences.language,
                reduceMotion: accessibilityReduceMotion,
                onExplorePremium: { handleRitualSoftUpsellExplore() },
                onDismiss: { handleRitualSoftUpsellDismiss() }
            )
            .padding(.top, 20)
            .transition(.opacity)
        }

        Color.clear.frame(height: 48)
    }

    /// NS-102 — calm 「何以如此」 under the lead fold (never auto-expands).
    @ViewBuilder
    private func provenanceSection(_ guidance: DailyGuidance) -> some View {
        let content = DailyProvenance.resolve(
            guidance: guidance,
            ziweiPalaceCue: ziweiPeekLine(guidance),
            language: preferences.language
        )
        if content.isEmpty {
            EmptyView()
        } else {
            DailyProvenanceView(
                content: content,
                language: preferences.language,
                reduceMotion: accessibilityReduceMotion,
                onOpenChart: {
                    navigation.selectedTab = .charts
                },
                onOpen: {
                    AnalyticsService.shared.trackDailyProvenanceOpen(
                        hasBazi: content.hasBazi,
                        hasZiwei: content.hasZiwei
                    )
                },
                onBaziView: {
                    AnalyticsService.shared.trackDailyProvenanceBaziView()
                },
                onZiweiView: {
                    AnalyticsService.shared.trackDailyProvenanceZiweiView()
                }
            )
            .opacity(appear ? 1 : 0)
            .accessibilityIdentifier("daily.provenance")
        }
    }

    /// NS-117 — 「兩種天氣」 when daily merge marks soft divergence (never in hero).
    @ViewBuilder
    private func softDivergenceSection(_ guidance: DailyGuidance) -> some View {
        if let content = DailySoftDivergence.resolve(payload: guidance.softDivergence) {
            DailySoftDivergenceView(
                content: content,
                language: preferences.language,
                reduceMotion: accessibilityReduceMotion,
                onOpenChart: {
                    navigation.selectedTab = .charts
                },
                onOpenProvenance: nil,
                onShown: {
                    AnalyticsService.shared.trackDailyDivergenceShown()
                },
                onBaziFocus: {
                    AnalyticsService.shared.trackDailyDivergenceBaziFocus()
                },
                onZiweiFocus: {
                    AnalyticsService.shared.trackDailyDivergenceZiweiFocus()
                },
                onChartHandoff: {
                    AnalyticsService.shared.trackDailyDivergenceChartHandoff(destination: "charts")
                }
            )
            .opacity(appear ? 1 : 0)
            .accessibilityIdentifier("daily.softDivergence")
        } else {
            EmptyView()
        }
    }

    /// Below-fold insight depth: full body, focus, term chips (NS-95 soft: expanded depth).
    private func insightDepth(_ guidance: DailyGuidance) -> some View {
        let chips = DailyTermLibrary.chips(in: guidance)
        return VStack(alignment: .leading, spacing: 16) {
            if let dm = guidance.dayMasterLabelZh, let dayPillar = guidance.dayPillarLabel {
                Text("\(dm)  ·  流日\(dayPillar)")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.9))
                    .tracking(1.2)
                    .opacity(appear ? 1 : 0)
            }

            Text(guidance.body)
                .font(NorthStarType.body(17))
                .foregroundStyle(Color.northStarParchment.opacity(0.88))
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(appear ? 1 : 0)
                .accessibilityIdentifier("daily.insight.body")

            Text("今日焦點  ·  \(guidance.focus)")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarCinnabar)
                .tracking(1.5)
                .opacity(appear ? 1 : 0)

            DailyTermChipRow(
                chips: chips,
                language: preferences.language,
                onTap: { chip in openTermExplain(chip, guidance: guidance) }
            )
            .opacity(appear ? 1 : 0)
            .accessibilityIdentifier("daily.insight.termChips")
        }
    }

    /// Short 紫微 clause for dual peek (reuses 流日 palace — no Chart navigation).
    private func ziweiPeekLine(_ guidance: DailyGuidance) -> String? {
        guard let chart = environment.chart,
              let dayPillar = guidance.dayPillarLabel else {
            return nil
        }
        let palace = liuriPalaceName(dayPillar: dayPillar, chart: chart)
        return "今日流日入\(palace)"
    }

    /// NS-99 analytics when MorningLead paints on unread skim.
    private func handleMorningLeadAppeared(content: MorningLead.Content) {
        guard !prefersSameDayGlance else { return }
        guard !firstViewportImpressionFired else { return }
        firstViewportImpressionFired = true
        AnalyticsService.shared.trackDailyFirstViewportImpression(
            dualAware: content.isDualAware,
            isSkeleton: content.isSkeleton
        )
        if !content.isSkeleton, !content.lead.isEmpty {
            let ms: Int = {
                guard let start = dailyAppearAt else { return 0 }
                return max(0, Int(Date().timeIntervalSince(start) * 1000))
            }()
            AnalyticsService.shared.trackTimeToFirstGuidanceMs(ms)
        }
    }

    /// NS-95 — open finite explain sheet for a chip (never auto-chains).
    private func openTermExplain(_ chip: DailyTermChip, guidance: DailyGuidance) {
        let identity = profile.map { dualIdentity(for: $0) } ?? nil
        let palace: String? = {
            guard let chart = environment.chart, let dayPillar = guidance.dayPillarLabel else {
                return nil
            }
            return liuriPalaceName(dayPillar: dayPillar, chart: chart)
        }()
        let explain = DailyTermLibrary.explain(
            for: chip,
            identity: identity,
            dayMasterLabelZh: guidance.dayMasterLabelZh,
            liuriPalaceName: palace
        )
        AnalyticsService.shared.trackDailyTermChipTap(
            glossaryKey: chip.glossaryKey,
            term: chip.display
        )
        // NS-135 — NS-95 explain marks the term learned for future 溫故.
        LearnedTermStore.markLearned(chip.glossaryKey)
        activeTermExplain = explain
    }

    /// NS-135 — resolve / paint at most one day-bound 溫故 chip.
    private func refreshWenguCandidate(guidance: DailyGuidance) {
        // Keep the in-flight sheet payload stable while presented.
        if showWenguSheet { return }
        let day = localCalendarDay.boundDay
        let lesson = DailyLessonLibrary.resolve(
            dayPillarLabel: guidance.dayPillarLabel,
            liuriMajorStars: liuriMajorStars(dayPillarLabel: guidance.dayPillarLabel)
        )
        let todayIds = WenGuResurfaceResolver.todayTermIds(
            guidance: guidance,
            extraTermIds: [lesson.glossaryKey]
        )
        guard let candidate = WenGuResurfaceResolver.resolve(
            todayTermIds: todayIds,
            dayKey: day
        ) else {
            wenguCandidate = nil
            return
        }
        WenGuResurfaceResolver.commitSurface(candidate, dayKey: day)
        wenguCandidate = candidate
        if !wenguShownAnalyticsFired,
           WenGuResurfaceStore.shouldFireShownAnalytics(dayKey: day) {
            WenGuResurfaceStore.markShownAnalytics(dayKey: day)
            wenguShownAnalyticsFired = true
            AnalyticsService.shared.trackWenguShown(termId: candidate.termId)
        }
    }

    @ViewBuilder
    private func wenguSection(_ guidance: DailyGuidance) -> some View {
        Group {
            if let candidate = wenguCandidate {
                WenGuResurfaceChip(
                    candidate: candidate,
                    language: preferences.language,
                    onTap: { openWenguSheet(candidate) }
                )
                .opacity(appear ? 1 : 0)
                .accessibilityIdentifier("wengu.surface.daily")
            }
        }
        .onAppear { refreshWenguCandidate(guidance: guidance) }
        .onChange(of: guidance.headline) { _, _ in
            refreshWenguCandidate(guidance: guidance)
        }
    }

    private func openWenguSheet(_ candidate: WenGuResurface.Candidate) {
        let day = localCalendarDay.boundDay
        WenGuResurfaceStore.markOpened(dayKey: day, termId: candidate.termId)
        AnalyticsService.shared.trackWenguOpen(termId: candidate.termId)
        showWenguSheet = true
    }

    private func handleWenguReturnDaily() {
        if let termId = wenguCandidate?.termId {
            AnalyticsService.shared.trackWenguReturnDaily(termId: termId)
        }
        showWenguSheet = false
        // Suppress further 溫故 chrome today after open + return.
        wenguCandidate = nil
    }

    private func handleWenguSeeTerms(_ candidate: WenGuResurface.Candidate) {
        LearnedTermStore.markLearned(candidate.termId)
        AnalyticsService.shared.trackExplainExpand(
            surface: "wengu",
            glossaryKey: candidate.termId,
            system: nil
        )
    }

    private func handleWenguMute(_ candidate: WenGuResurface.Candidate) {
        LearnedTermStore.mute(candidate.termId)
        showWenguSheet = false
        wenguCandidate = nil
    }

    private func dismissTermExplainSheet() {
        if let explain = activeTermExplain {
            AnalyticsService.shared.trackDailyTermSheetDismiss(
                glossaryKey: explain.glossaryKey,
                term: explain.title
            )
        }
        activeTermExplain = nil
    }

    /// Secondary 「學多一點」 → NS-68 / NS-47 via NS-69 routing table.
    private func routeTermExplainToExplore(_ explain: DailyTermExplain) {
        AnalyticsService.shared.trackDailyTermToExplore(
            glossaryKey: explain.glossaryKey,
            term: explain.title,
            exploreModuleId: explain.exploreModuleId
        )
        let catalog = ChartExploreCatalog.term(forKey: explain.glossaryKey)
        chartExploreHandoff.openExploreFromChart(
            glossaryKey: explain.glossaryKey,
            titleHint: explain.title,
            chartSystem: catalog?.chartSystem ?? .ziwei,
            highlight: catalog?.highlight ?? .generic(explain.title),
            offersDualNudge: catalog?.offersDualNudge ?? false
        )
        activeTermExplain = nil
        navigation.selectedTab = .explore
    }

    /// NS-64 — one curiosity-loop lesson tied to today's 干支 or 流日 star.
    private func dailyLessonSection(_ guidance: DailyGuidance) -> some View {
        let lesson = DailyLessonLibrary.resolve(
            dayPillarLabel: guidance.dayPillarLabel,
            liuriMajorStars: liuriMajorStars(dayPillarLabel: guidance.dayPillarLabel)
        )
        return DailyLessonCard(
            lesson: lesson,
            language: preferences.language,
            onOpen: {
                AnalyticsService.shared.trackDailyLessonOpen(
                    lessonId: lesson.id,
                    kind: lesson.kind.rawValue,
                    term: lesson.termZh
                )
            },
            onComplete: {
                AnalyticsService.shared.trackDailyLessonComplete(
                    lessonId: lesson.id,
                    kind: lesson.kind.rawValue,
                    term: lesson.termZh
                )
            },
            onLearnMore: {
                // Secondary path → Explore 命理學堂 (NS-47 glossary stub / academy).
                navigation.selectedTab = .explore
            }
        )
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 8)
        .accessibilityIdentifier("dailyLesson.surface.daily")
    }

    /// NS-66 / NS-111 — evening reflection card, or 「今晚已收」 glance when complete.
    @ViewBuilder
    private func eveningWindDownSection(_ guidance: DailyGuidance, profile: LocalUserProfile) -> some View {
        let content = EveningWindDownLibrary.resolve(guidance: guidance)
        let showGlance = EveningCompleteStore.shouldPresentGlance(
            eveningEnabled: true,
            ritualCompleteForNight: eveningComplete,
            userExpanded: eveningExpandedFromGlance
        )
        if showGlance {
            eveningCompleteGlanceContent(guidance: guidance, content: content, profile: profile)
        } else {
            EveningWindDownCard(
                content: content,
                language: preferences.language,
                profileId: profile.id,
                onShown: {
                    AnalyticsService.shared.trackEveningWindDownShown(dayKey: content.dayKey)
                },
                onJournalSaved: {
                    AnalyticsService.shared.trackEveningJournalSaved(dayKey: content.dayKey)
                    completeEveningWindDown(content: content, via: "save_note")
                },
                onCloseTonight: {
                    completeEveningWindDown(content: content, via: "close_tonight")
                },
                onMorningSeedSet: { text in
                    handleEveningMorningSeedSet(text)
                },
                keptDailyLine: DailyLineBookmark.eveningContextLine(today: content.dayKey),
                onKeptLineDismiss: {
                    DailyLineBookmark.dismissEveningContext(today: content.dayKey)
                }
            )
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 8)
            .accessibilityIdentifier("eveningWindDown.surface.daily")
        }
    }

    /// NS-111 — calm 「今晚已收」 glance (identity-safe; no streak / missed-night chrome).
    private func eveningCompleteGlanceContent(
        guidance: DailyGuidance,
        content: EveningWindDownContent,
        profile: LocalUserProfile
    ) -> some View {
        let takeaway = EveningCompleteStore.resolveTakeaway(
            liveSentence: content.dualSentence(language: preferences.language),
            dayKey: content.dayKey
        )
        return EveningCompleteGlanceView(
            identityLine: identityChip(profile, guidance: guidance),
            takeaway: takeaway,
            language: preferences.language,
            reduceMotion: accessibilityReduceMotion,
            onExpand: {
                eveningExpandedFromGlance = true
                AnalyticsService.shared.trackEveningReopenGlance(expanded: true)
            }
        )
        .onAppear {
            guard !eveningGlanceAnalyticsFired else { return }
            eveningGlanceAnalyticsFired = true
            AnalyticsService.shared.trackEveningReopenGlance(expanded: false)
        }
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 8)
        .accessibilityIdentifier("eveningComplete.surface.daily")
    }

    /// NS-111 — mark tonight complete, cancel pending evening nudge, show glance.
    private func completeEveningWindDown(content: EveningWindDownContent, via: String) {
        EveningCompleteStore.cacheTakeaway(
            content.dualSentence(language: preferences.language),
            dayKey: content.dayKey
        )
        _ = EveningCompleteStore.markComplete()
        eveningComplete = true
        eveningExpandedFromGlance = false
        eveningGlanceAnalyticsFired = false
        AnalyticsService.shared.trackEveningComplete(dayKey: content.dayKey, via: via)
        Task {
            await DailyReminderScheduler.cancelEveningWindDownTonight()
        }
    }

    /// Major stars sitting in today's 流日 palace (for star-anchored lessons).
    private func liuriMajorStars(dayPillarLabel: String?) -> [String] {
        guard let chart = environment.chart,
              let dayPillar = dayPillarLabel,
              dayPillar.count >= 2 else { return [] }
        let branchChar = String(dayPillar.suffix(1))
        let branches = ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]
        guard let branchIdx = branches.firstIndex(of: branchChar) else { return [] }
        guard let palaces = chart.ziwei?["palaces"] as? [[String: Any]] else { return [] }
        for palace in palaces {
            if let bi = palace["branch_index"] as? Int, bi == branchIdx {
                if let stars = palace["stars"] as? [[String: Any]] {
                    return stars.compactMap { star in
                        guard let name = star["name"] as? String else { return nil }
                        let cls = (star["class"] as? String) ?? (star["category"] as? String) ?? ""
                        if cls.contains("major") || cls.contains("主星") {
                            return name
                        }
                        // Fallback: known fourteen majors by name.
                        let majors = [
                            "紫微", "天機", "太陽", "武曲", "天同", "廉貞",
                            "天府", "太陰", "貪狼", "巨門", "天相", "天梁", "七殺", "破軍",
                        ]
                        return majors.contains(name) ? name : nil
                    }
                }
            }
        }
        return []
    }

    /// 紫微流日 section — shows which natal palace today activates (NS-32 AC2).
    private func ziweiTransit(_ guidance: DailyGuidance) -> some View {
        Group {
            if let chart = environment.chart,
               let dayPillar = guidance.dayPillarLabel {
                let palaceName = liuriPalaceName(dayPillar: dayPillar, chart: chart)
                VStack(alignment: .leading, spacing: 8) {
                    Text("紫微流日")
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.8))
                        .tracking(2)

                    Text("今日流日入\(palaceName)")
                        .font(NorthStarType.body(17))
                        .foregroundStyle(Color.northStarParchment.opacity(0.9))
                        .lineSpacing(4)
                }
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 8)
            }
        }
    }

    private func liuriPalaceName(dayPillar: String, chart: DualChartResponse) -> String {
        guard dayPillar.count >= 2 else { return "命宮" }
        let branchChar = String(dayPillar.suffix(1))
        let branches = ["子","丑","寅","卯","辰","巳","午","未","申","酉","戌","亥"]
        guard let branchIdx = branches.firstIndex(of: branchChar) else { return "命宮" }
        if let palaces = chart.ziwei?["palaces"] as? [[String: Any]] {
            for palace in palaces {
                if let bi = palace["branch_index"] as? Int, bi == branchIdx {
                    return (palace["name"] as? String) ?? "命宮"
                }
            }
        }
        return "命宮"
    }

    /// NS-130 — compact 「今天我關心」 chips above weather (never in hero).
    @ViewBuilder
    private func focusLensPicker(_ guidance: DailyGuidance) -> some View {
        let dayKey = localCalendarDay.boundDay
        let selected = DailyFocusLens.effectiveDomainID(
            from: guidance,
            userOverrideID: focusLensOverrideID
        )
        DailyFocusLensPicker(
            domains: DailyFocusLens.domains,
            selectedDomainID: selected,
            language: preferences.language,
            reduceMotion: accessibilityReduceMotion,
            onShown: { domainID in
                guard DailyFocusLensStore.shouldFireShownAnalytics(dayKey: dayKey) else { return }
                AnalyticsService.shared.trackDailyFocusLensShown(domainId: domainID)
            },
            onChanged: { domainID in
                let engine = DailyWeatherScoreMapper.focusDomainID(
                    focusTag: guidance.focus,
                    categories: guidance.categories
                )
                DailyFocusLensStore.setOverrideDomainID(
                    domainID,
                    dayKey: dayKey,
                    engineDomainID: engine
                )
                focusLensOverrideID = DailyFocusLensStore.overrideDomainID(dayKey: dayKey)
                let effective = DailyFocusLens.effectiveDomainID(
                    from: guidance,
                    userOverrideID: focusLensOverrideID
                )
                AnalyticsService.shared.trackDailyFocusLensChanged(domainId: effective)
            }
        )
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 8)
        .accessibilityIdentifier("dailyFocusLens.surface.daily")
    }

    /// NS-144 — calm hard-day framing + one lead + one 「可選」 move (never cruelty).
    @ViewBuilder
    private func hardDaySection(_ guidance: DailyGuidance) -> some View {
        if let composition = HardDaySignal.composition(from: guidance) {
            // NS-102 provenance stays available via provenanceSection (above fold);
            // hop omitted here so we never ship a dead button.
            HardDayCompositionView(
                composition: composition,
                language: preferences.language,
                reduceMotion: accessibilityReduceMotion,
                onOpenProvenance: nil,
                onShown: {
                    AnalyticsService.shared.trackDailyHardDayShown(
                        trigger: composition.trigger.rawValue,
                        lowMeterCount: composition.lowMeterCount,
                        hasPrimaryJi: composition.hasPrimaryJi
                    )
                },
                onOptionalMoveTapped: {
                    AnalyticsService.shared.trackDailyHardDayOptionalMoveTapped(
                        trigger: composition.trigger.rawValue
                    )
                    // NS-158 — hard-day gentle 「可選」 may also become the soft day-carry.
                    let day = localCalendarDay.boundDay
                    let prefer = DailyFocusLens.effectiveDomainID(
                        from: guidance,
                        userOverrideID: focusLensOverrideID
                    )
                    let pair = DailyAgencyOptionMapper.items(
                        from: guidance,
                        preferDomainID: prefer
                    )
                    if let match = pair.choose.first(where: {
                        $0.phraseZh == composition.optionalMoveZh
                    }) ?? pair.choose.first {
                        handleDailyCarrySet(item: match, dayKey: day)
                    }
                }
            )
            .opacity(appear ? 1 : 0)
            .accessibilityIdentifier("hardDay.surface.daily")
        } else {
            EmptyView()
        }
    }

    /// NS-88 — 「今日氣象」 ink/gold bands; focus free; no casino TabView.
    private func weatherScores(_ guidance: DailyGuidance) -> some View {
        let meters = DailyWeatherScoreMapper.meters(
            from: guidance,
            isPremium: environment.entitlementStore.isPremium,
            focusOverrideID: focusLensOverrideID
        )
        let hard = HardDaySignal.isHardDay(guidance)
        return DailyWeatherScoreStrip(
            meters: meters,
            language: preferences.language,
            onFocusView: {
                let focusID = meters.first(where: \.isFocus)?.id ?? "career"
                AnalyticsService.shared.trackDailyScoreFocusView(domainId: focusID)
            },
            onTap: { meter in
                AnalyticsService.shared.trackDailyScoreTap(
                    domainId: meter.id,
                    band: meter.band.rawValue,
                    isFocus: meter.isFocus
                )
            },
            onPremiumDepthTap: { meter in
                requestRitualPaywall(
                    intent: .userTappedPremiumDepth,
                    highlight: .fullTimelines,
                    surface: meter.id
                )
            },
            isHardDay: hard
        )
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 8)
        .accessibilityIdentifier("dailyWeather.surface.daily")
    }

    /// NS-89 — 宜忌 as 「今日可選 / 今日緩一緩」 agency options (not 黃曆 doom).
    /// NS-158 — optional 「落實」 on 可選 + mid-day 「今日落實」 glance crumb.
    private func yiJi(_ guidance: DailyGuidance) -> some View {
        let day = localCalendarDay.boundDay
        let prefer = DailyFocusLens.effectiveDomainID(
            from: guidance,
            userOverrideID: focusLensOverrideID
        )
        let pair = DailyAgencyOptionMapper.items(
            from: guidance,
            preferDomainID: prefer
        )
        return VStack(alignment: .leading, spacing: 12) {
            if let phrase = dailyCarryPhrase, !phrase.isEmpty {
                DailyCarryCrumb(
                    phrase: phrase,
                    language: preferences.language,
                    onClear: { handleDailyCarryClear(dayKey: day, surface: "daily") },
                    onAppearGlance: {
                        handleDailyCarryGlanceShown(dayKey: day, surface: "daily")
                    }
                )
                .accessibilityIdentifier("dailyCarry.surface.midDay")
            }
            DailyAgencyOptionsView(
                chooseItems: pair.choose,
                easeItems: pair.ease,
                language: preferences.language,
                onTap: { item in
                    AnalyticsService.shared.trackDailyAgencyTap(
                        column: item.column.rawValue,
                        itemId: item.id
                    )
                },
                carriedItemId: dailyCarryItemId,
                onCarry: { item in
                    handleDailyCarrySet(item: item, dayKey: day)
                },
                onClearCarry: {
                    handleDailyCarryClear(dayKey: day, surface: "daily")
                }
            )
        }
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 8)
        .accessibilityIdentifier("dailyAgency.surface.daily")
    }

    /// Reload NS-130 override for the current ritual day key.
    private func refreshFocusLensOverride() {
        focusLensOverrideID = DailyFocusLensStore.overrideDomainID(
            dayKey: localCalendarDay.boundDay
        )
    }

    /// NS-103 soft share (plain text) + NS-46 Stories card (branded PNG).
    ///
    /// Soft share sits below the fold so it never blocks NS-99 first-open skim
    /// and never auto-presents on open / 「今日已讀」. IG Stories templates stay
    /// on NS-46 delivery; **composition** (sentence-first / meter-off) is NS-131.
    private func shareSection(_ profile: LocalUserProfile, guidance: DailyGuidance) -> some View {
        let identity: String = {
            if let dual = dualIdentity(for: profile)?.summary, !dual.isEmpty {
                return dual
            }
            if let chart = environment.chart, !chart.identity.summary.isEmpty {
                return chart.identity.summary
            }
            return guidance.dayMasterLabelZh ?? ""
        }()
        let softPayload = DailySoftShare.resolve(
            headline: guidance.headline,
            body: guidance.body,
            identityLine: identity.isEmpty ? nil : identity,
            language: preferences.language
        )
        let storiesComposition = DailyShareComposition.resolve(
            headline: guidance.headline,
            identityLine: identity.isEmpty ? nil : identity,
            includeWeatherBand: storiesIncludeWeather,
            guidance: guidance,
            focusOverrideID: focusLensOverrideID,
            language: preferences.language
        )
        let weatherToggleLabel = preferences.language == .en
            ? DailyShareComposition.SoftCopy.weatherToggleEn
            : DailyShareComposition.SoftCopy.weatherToggleZh
        let weatherToggleHint = preferences.language == .en
            ? DailyShareComposition.SoftCopy.weatherToggleHintEn
            : DailyShareComposition.SoftCopy.weatherToggleHintZh
        let storiesCaption = preferences.language == .en
            ? DailyShareComposition.SoftCopy.storiesCaptionEn
            : DailyShareComposition.SoftCopy.storiesCaptionZh

        return VStack(alignment: .leading, spacing: 18) {
            if let payload = softPayload {
                DailySoftShareBar(
                    payload: payload,
                    language: preferences.language,
                    reduceMotion: accessibilityReduceMotion,
                    onShareTap: {
                        AnalyticsService.shared.trackDailySoftShareTap(
                            hasIdentity: payload.identityLine != nil
                        )
                    },
                    onCopy: {
                        AnalyticsService.shared.trackDailySoftShareCopy(
                            hasIdentity: payload.identityLine != nil
                        )
                    },
                    onShareComplete: {
                        AnalyticsService.shared.trackDailySoftShareComplete(
                            hasIdentity: payload.identityLine != nil
                        )
                    }
                )
                .accessibilityIdentifier("dailySoftShare.surface.daily")
            }

            // NS-46 delivery + NS-131 sentence-first composition.
            // Keep 「分享今日」 caption for NS-46 source contract; button still says
            // 「分享到限時動態」 inside ShareCardPreviewButton.
            VStack(alignment: .leading, spacing: 10) {
                Text("分享今日")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.8))
                    .tracking(2)

                // Optional weather band — off by default; never meters / 忌 lists.
                Toggle(isOn: $storiesIncludeWeather) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(weatherToggleLabel)
                            .font(NorthStarType.body(14))
                            .foregroundStyle(Color.northStarParchment)
                        Text(weatherToggleHint)
                            .font(NorthStarType.caption(11))
                            .foregroundStyle(Color.northStarParchment.opacity(0.5))
                    }
                }
                .tint(Color.northStarGold)
                .accessibilityIdentifier("shareCard.weatherToggle")

                if let service = shareServiceHolder.service {
                    ShareCardPreviewButton(
                        service: service,
                        displayName: profile.displayName,
                        composition: storiesComposition,
                        headline: guidance.headline,
                        bodyText: storiesComposition?.weatherLabel ?? "",
                        identityLine: identity,
                        accessToken: environment.authSessionStore.bearerToken
                    )
                }
                Text(storiesCaption)
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.45))
            }
        }
        .opacity(appear ? 1 : 0)
        .accessibilityIdentifier("daily.shareSection")
    }

    /// NS-78 — 「今日已讀」 control → soft ink-fade done banner (no streak / day-X).
    private func morningRitualCompleteSection(_ guidance: DailyGuidance) -> some View {
        let skimReady = identityVisible && primaryInsightSeen && !guidance.headline.isEmpty
        let secondary: String? = {
            guard ritualComplete else { return nil }
            // Max 1 quiet secondary nudge — optional 今日一識 curiosity (NS-64), dismissible.
            let lesson = DailyLessonLibrary.resolve(
                dayPillarLabel: guidance.dayPillarLabel,
                liuriMajorStars: liuriMajorStars(dayPillarLabel: guidance.dayPillarLabel)
            )
            if DailyLessonProgressStore.isCompleted(dayKey: lesson.dayKey) {
                return nil
            }
            return preferences.language == .en
                ? MorningRitualCompleteCopy.secondaryNudgeEn
                : MorningRitualCompleteCopy.secondaryNudgeZh
        }()

        return VStack(alignment: .leading, spacing: 12) {
            // Unread CTA lives in MorningLead (NS-99 skim); footer keeps done banner
            // + scroll-path mark-done for NS-78.
            MorningRitualCompleteFooter(
                isComplete: ritualComplete,
                canMarkDone: skimReady,
                language: preferences.language,
                secondaryNudgeTitle: secondary,
                onExplicitDone: { performMorningRitualComplete(usedExplicitDone: true) },
                onSecondaryNudge: secondary == nil
                    ? nil
                    : {
                        // Quiet scroll-adjacent path: open Explore academy (NS-47/64).
                        navigation.selectedTab = .explore
                    }
            )
            .sensoryFeedback(.success, trigger: ritualComplete)
            .opacity(appear ? 1 : 0)

            HStack {
                Spacer()
                Text(environment.chartSyncLabel)
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.4))
            }
        }
        .accessibilityIdentifier("morningRitual.completeSection")
    }

    private var todayLabel: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_Hant_HK")
        f.dateFormat = "M月d日 EEEE"
        return f.string(from: .now).uppercased()
    }

    private func identityChip(_ profile: LocalUserProfile, guidance: DailyGuidance) -> String {
        if let chart = environment.chart {
            return chart.identity.summary
        }
        if let dm = guidance.dayMasterLabelZh {
            let name = profile.displayName.isEmpty ? "你" : profile.displayName
            return "\(name) · \(dm)"
        }
        let name = profile.displayName.isEmpty ? "你" : profile.displayName
        return "\(name) · \(profile.cityNameZh)"
    }

    /// NS-63 — dual identity for the daypart greeting on Daily.
    private func dualIdentity(for profile: LocalUserProfile) -> DualIdentitySummary? {
        DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart),
            profile: profile
        )
    }

    // MARK: - NS-98 same-day 「已收到」 glance

    /// Compact glance when ritual is complete for the local day (no unread restart).
    @ViewBuilder
    private func sameDayGlanceContent(
        profile: LocalUserProfile,
        guidance: DailyGuidance
    ) -> some View {
        let day = localCalendarDay.boundDay
        let takeaway = SameDayReopenGlance.resolveTakeaway(
            liveHeadline: guidance.headline,
            dayKey: day
        )
        let identity = dualIdentity(for: profile)?.summary
        // NS-112 — optional chosen line on glance; never re-ask the micro-intent.
        let chosenLine = MorningMicroIntentStore.glanceLine(
            dayKey: day,
            language: preferences.language
        )
        // NS-145 — private kept line on calm glance (not a second Daily gen).
        let keptLine = DailyLineBookmark.keptLine(today: day)
        // NS-158 — soft 「今日落實」 on calm glance (day-bound; never guilt).
        let carryPhrase = DailyCarry.carriedPhrase(today: day)
        SameDayReopenGlanceView(
            identityLine: identity,
            takeaway: takeaway,
            language: preferences.language,
            reduceMotion: accessibilityReduceMotion,
            onExpand: { expandSameDayGlance() },
            chosenMicroIntentLine: chosenLine,
            keptDailyLine: keptLine,
            onKeptLineAppeared: { handleDailyLineBookmarkReshown(dayKey: day) },
            carriedPhrase: carryPhrase,
            onCarryAppeared: { handleDailyCarryGlanceShown(dayKey: day, surface: "glance") },
            onClearCarry: { handleDailyCarryClear(dayKey: day, surface: "glance") }
        )
        .opacity(appear ? 1 : 0)
        .onAppear { trackSameDayGlanceShownIfNeeded() }
    }

    /// Quiet return to glance after intentional expand or section deep-link.
    private var sameDayCollapseBar: some View {
        let copy = SameDayReopenGlanceCopy.resolve(language: preferences.language)
        return Button(action: collapseSameDayGlance) {
            Text(copy.collapseCTA)
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarGold.opacity(0.95))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("sameDayGlance.collapseCTA")
        .accessibilityLabel(SameDayReopenGlanceCopy.collapseEn)
    }

    /// Consume section deep-link or reset to glance-first on fresh Daily open.
    private func applySameDayReopenRouting() {
        if let _ = navigation.consumePendingDailySection() {
            forcedSectionActive = true
            dailyExpandedFromGlance = true
            glanceShownAnalyticsFired = false
            return
        }
        // Cold/warm open without a forced section → glance first when complete.
        forcedSectionActive = false
        dailyExpandedFromGlance = false
        glanceShownAnalyticsFired = false
    }

    private func trackSameDayGlanceShownIfNeeded() {
        guard prefersSameDayGlance, !glanceShownAnalyticsFired else { return }
        glanceShownAnalyticsFired = true
        AnalyticsService.shared.trackSameDayReopenGlance(expanded: false)
    }

    private func expandSameDayGlance() {
        withAnimation(accessibilityReduceMotion ? nil : .easeInOut(duration: 0.35)) {
            dailyExpandedFromGlance = true
            forcedSectionActive = false
        }
        AnalyticsService.shared.trackSameDayReopenGlance(expanded: true)
        // NS-154 — expand after early close keeps complete; no undo-done guilt sheet.
        trackEarlyCloseThenExpandIfNeeded(
            dayKey: localCalendarDay.boundDay,
            via: "glance_expand"
        )
        // Soft surfaces may still run after intentional expand (not mid-glance).
        Task { await considerWidgetInstallEducation(trigger: "ritual_already_complete") }
    }

    private func collapseSameDayGlance() {
        withAnimation(accessibilityReduceMotion ? nil : .easeInOut(duration: 0.3)) {
            dailyExpandedFromGlance = false
            forcedSectionActive = false
            glanceShownAnalyticsFired = false
        }
    }

    // MARK: - NS-112 morning micro-intent

    private func handleMicroIntentShown(dayKey: String) {
        guard MorningMicroIntentStore.shouldFireShownAnalytics(dayKey: dayKey) else { return }
        AnalyticsService.shared.trackMorningMicroIntentShown(dayKey: dayKey)
        MorningMicroIntentStore.markShownAnalyticsFired(dayKey: dayKey)
    }

    private func handleMicroIntentChoose(
        candidate: MorningMicroIntentCandidate?,
        dayKey: String
    ) {
        guard let candidate else { return }
        guard MorningMicroIntentStore.markChosen(phrase: candidate.phraseZh) else { return }
        microIntentOutcome = .chosen
        if MorningMicroIntentStore.shouldFireTerminalAnalytics(dayKey: dayKey) {
            AnalyticsService.shared.trackMorningMicroIntentChosen(dayKey: dayKey)
            MorningMicroIntentStore.markTerminalAnalyticsFired(dayKey: dayKey)
        }
    }

    private func handleMicroIntentSkip(dayKey: String, via: String) {
        guard MorningMicroIntentStore.markSkipped() else {
            microIntentOutcome = MorningMicroIntentStore.outcome(dayKey: dayKey)
            return
        }
        withAnimation(accessibilityReduceMotion ? nil : .easeInOut(duration: 0.25)) {
            microIntentOutcome = .skipped
        }
        if MorningMicroIntentStore.shouldFireTerminalAnalytics(dayKey: dayKey) {
            AnalyticsService.shared.trackMorningMicroIntentSkipped(dayKey: dayKey, via: via)
            MorningMicroIntentStore.markTerminalAnalyticsFired(dayKey: dayKey)
        }
    }

    /// NS-154 — Stage A 「今天先到這」 → same NS-78 complete day-key + done chrome.
    private func performMorningEarlyClose() {
        guard MorningEarlyClose.shouldOfferEarlyClose(
            stagingActive: morningStagingActive,
            stageBExpanded: morningStageBExpanded,
            ritualComplete: ritualComplete
        ) else { return }

        let day = localCalendarDay.boundDay
        let already = MorningRitualStore.isComplete(dayKey: day)
        performMorningRitualComplete(usedExplicitDone: true, usedEarlyClose: true)
        guard MorningRitualStore.isComplete(dayKey: day) else { return }

        MorningEarlyClose.markEarlyClose(dayKey: day)
        MorningMidResume.save(dayKey: day, phase: .complete)
        showMorningMidResumeChip = false
        if !already {
            AnalyticsService.shared.trackMorningEarlyClose(
                dayKey: day,
                durationSec: MorningRitualStore.durationSeconds()
            )
        }
        // End staging for this paint — NS-98 glance / done chrome takes over.
        morningStagingActive = false
        morningStageBExpanded = true
    }

    /// Fire `morning_early_close_then_expand` once when depth opens after early close.
    private func trackEarlyCloseThenExpandIfNeeded(dayKey: String, via: String) {
        guard MorningEarlyClose.shouldFireThenExpand(dayKey: dayKey) else { return }
        MorningEarlyClose.markThenExpandFired(dayKey: dayKey)
        AnalyticsService.shared.trackMorningEarlyCloseThenExpand(dayKey: dayKey, via: via)
    }

    /// NS-78 — mark morning ritual complete via explicit 「今日已讀」 (or check-in / early-close path).
    private func performMorningRitualComplete(
        usedExplicitDone: Bool,
        usedCheckIn: Bool = false,
        usedEarlyClose: Bool = false
    ) {
        var condition = MorningRitualCompleteCondition(
            identityVisible: identityVisible,
            primaryInsightSeen: primaryInsightSeen,
            usedCheckIn: usedCheckIn,
            usedExplicitDone: usedExplicitDone || usedEarlyClose
        )
        // Skim surfaces already appeared — treat as seen when user taps done.
        if !condition.identityVisible { condition.identityVisible = true }
        if !condition.primaryInsightSeen { condition.primaryInsightSeen = true }

        let day = localCalendarDay.boundDay
        let already = MorningRitualStore.isComplete(dayKey: day)
        guard MorningRitualStore.markComplete(condition: condition) else { return }

        // NS-155 — complete ends resume; chip never shows on completed days.
        MorningMidResume.save(dayKey: day, phase: .complete)
        showMorningMidResumeChip = false

        // NS-112 — 「今日已讀」 without a prior choose is a first-class skip.
        if MorningMicroIntentStore.outcome(dayKey: day) == .pending {
            handleMicroIntentSkip(dayKey: day, via: "mark_done")
        }

        showMorningSnoozeOffer = false
        withAnimation(.easeInOut(duration: 0.45)) {
            ritualComplete = true
        }

        if !already, MorningRitualStore.shouldFireAnalytics(dayKey: day) {
            AnalyticsService.shared.trackMorningRitualComplete(
                durationSec: MorningRitualStore.durationSeconds(),
                usedExplicitDone: usedExplicitDone
            )
            MorningRitualStore.markAnalyticsFired(dayKey: day)
        }

        // NS-110 — republish App Group with 「已讀」 + reloadTimelines (no app reopen needed).
        if let profile {
            let guidance = dailyGuidance(for: profile)
            WidgetDailyPublisher.publish(
                guidance: guidance,
                identity: identityChip(profile, guidance: guidance),
                isPremium: environment.entitlementStore.isPremium,
                isRead: true
            )
        } else {
            _ = WidgetDailyPublisher.markRead()
        }

        // NS-100 — 「今日已讀」 is a stronger ritual-done signal; cancel morning + sync.
        if let profile {
            Task {
                await DailyReminderScheduler.cancelTodaysMorningIfRitualDone(profile: profile)
                await PushNotificationService.reportRitualDone(
                    apiClient: environment.apiClient,
                    accessToken: environment.authSessionStore.bearerToken,
                    signal: "ritual_complete"
                )
            }
        }

        // NS-116 — optional soft upsell after 「今日已讀」 (banner, not mid-ritual modal).
        considerRitualSoftUpsell()

        // NS-126 — lifetime gate for optional cue soft offer.
        MorningStackCue.markEverCompleted()
        // NS-140 — lifetime gate for optional 「昨夜所念」 soft offer.
        MorningSeed.markEverCompleted()
        // Completed day never re-shows a pending morning seed.
        morningSeedText = nil

        // NS-109 → NS-96 / NS-97 — auth soft-ask, then widget edu / evening / 合盤 → NS-126 → NS-140.
        Task { await considerAuthSoftAsk(trigger: "ritual_complete") }
    }

    // MARK: - NS-116 Daily ritual paywall policy

    /// Resolve current ritual phase for paywall gating.
    private func currentRitualPhase(leadReadable: Bool = true) -> DailyRitualPaywallPolicy.Phase {
        DailyRitualPaywallPolicy.phase(
            isLoading: localCalendarDay.isAwaitingTodayPayload,
            ritualComplete: ritualComplete || MorningRitualStore.isComplete(),
            leadReadable: leadReadable,
            depthExpanded: dailyExpandedFromGlance || forcedSectionActive
        )
    }

    /// Present SoftPaywall only when policy allows; otherwise track a mid-ritual block.
    private func requestRitualPaywall(
        intent: DailyRitualPaywallPolicy.Intent,
        highlight: PremiumFeature,
        surface: String
    ) {
        // NS-141 — Stage A never presents paywall sheets.
        if morningStagingActive && !morningStageBExpanded {
            AnalyticsService.shared.trackDailyPaywallBlockedMidRitual(
                reason: "morning_stage_a",
                phase: currentRitualPhase().rawValue,
                intent: intent.rawValue,
                surface: surface
            )
            return
        }
        let phase = currentRitualPhase()
        let isPremium = environment.entitlementStore.isPremium
        switch DailyRitualPaywallPolicy.requestPresent(
            phase: phase,
            intent: intent,
            isPremium: isPremium
        ) {
        case .allow:
            ritualPaywallHighlight = highlight
            showRitualPaywall = true
        case .block(let reason):
            if reason == "mid_ritual"
                || intent == .autoColdOpen
                || intent == .autoMidScroll
                || intent == .timedPop {
                AnalyticsService.shared.trackDailyPaywallBlockedMidRitual(
                    reason: reason,
                    phase: phase.rawValue,
                    intent: intent.rawValue,
                    surface: surface
                )
            }
        }
    }

    /// After 「今日已讀」, maybe show the dismissible soft-upsell banner (free tier).
    private func considerRitualSoftUpsell() {
        let day = localCalendarDay.boundDay
        let isPremium = environment.entitlementStore.isPremium
        guard DailyRitualPaywallPolicy.shouldShowSoftUpsell(
            ritualComplete: true,
            isPremium: isPremium,
            dayKey: day
        ) else { return }
        DailyRitualPaywallPolicy.markSoftUpsellShown(dayKey: day)
        AnalyticsService.shared.trackDailySoftUpsellAfterComplete(dayKey: day)
        withAnimation(accessibilityReduceMotion ? nil : .easeInOut(duration: 0.28)) {
            showRitualSoftUpsell = true
        }
    }

    private func handleRitualSoftUpsellExplore() {
        showRitualSoftUpsell = false
        requestRitualPaywall(
            intent: .afterCompleteSoftAsk,
            highlight: .fullTimelines,
            surface: "soft_upsell_banner"
        )
    }

    private func handleRitualSoftUpsellDismiss() {
        let day = localCalendarDay.boundDay
        DailyRitualPaywallPolicy.markSoftUpsellDismissed(dayKey: day)
        AnalyticsService.shared.trackDailySoftUpsellDismiss(dayKey: day)
        withAnimation(accessibilityReduceMotion ? nil : .easeInOut(duration: 0.22)) {
            showRitualSoftUpsell = false
        }
    }
}

/// Identifiable wrapper so ``DailyTermExplain`` can drive `.sheet(item:)` (NS-95).
private struct DailyTermExplainSheetItem: Identifiable {
    let explain: DailyTermExplain
    var id: String { "\(explain.glossaryKey)|\(explain.title)" }
}

/// NS-141 — PreferenceKey for Stage A cluster height (scroll expand threshold).
private struct MorningStageAHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Holds ``ShareCardService`` so Daily can bind the live ``APIClient`` on appear.
@MainActor
private final class ShareServiceHolder: ObservableObject {
    @Published var service: ShareCardService?

    func bind(apiClient: APIClient) {
        if service == nil {
            service = ShareCardService(apiClient: apiClient)
        }
    }
}
