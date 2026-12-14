import SwiftUI
import SwiftData
import UIKit

struct RootView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var preferences: AppPreferencesStore
    @EnvironmentObject private var activeProfileStore: ActiveProfileStore
    @EnvironmentObject private var navigation: AppNavigationStore
    @EnvironmentObject private var localCalendarDay: LocalCalendarDayStore
    @Environment(\.scenePhase) private var scenePhase
    @Query private var profiles: [LocalUserProfile]

    @State private var welcomeBackContent: WelcomeBackContent?
    @State private var showWelcomeBack = false
    @State private var longGapContent: LongGapReentryContent?
    @State private var showLongGap = false
    @State private var midQuietContent: MidQuietReentryContent?
    @State private var showMidQuiet = false
    /// Tracks whether the mid-quiet primary CTA already fired (avoid double dismiss analytics).
    @State private var midQuietDidContinue = false
    @State private var pauseResumeContent: PauseResumeContent?
    @State private var showPauseResume = false
    /// Tracks whether the Pause-resume primary CTA already fired (avoid double dismiss analytics).
    @State private var pauseResumeDidContinue = false
    @State private var lastCardHeadline: String?
    @State private var lastCardBody: String?
    /// NS-77 — avoid double-firing morning land on onAppear + scenePhase.active.
    @State private var didApplyColdOpenThisActivation = false
    /// NS-113 — first ensureBound this process is `cold_open`; later actives are `foreground`.
    @State private var didBindLocalDayThisProcess = false

    private var onboarded: LocalUserProfile? {
        profiles.first(where: \.hasCompletedOnboarding)
    }

    var body: some View {
        Group {
            if onboarded != nil {
                MainTabView()
            } else {
                OnboardingView()
            }
        }
        .preferredColorScheme(preferences.appearance.colorScheme)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                // Allow another cold-open evaluation on the next foreground.
                didApplyColdOpenThisActivation = false
                return
            }
            // NS-138 — flush widget mark analytics + adopt shared received on foreground.
            _ = AnalyticsService.shared.flushWidgetMarkReceivedPending()
            _ = MorningRitualStore.adoptSharedReceived(dayKey: MorningRitualStore.dayKey())
            // NS-113 — rebind Daily when the local calendar day advanced while backgrounded.
            ensureLocalCalendarDayBound(trigger: didBindLocalDayThisProcess ? .foreground : .coldOpen)
            guard let profile = onboarded else { return }
            // NS-77 — morning cold/warm open lands on 每日 (before re-entry sheets).
            applyColdOpenDaypartIfNeeded()
            // NS-70 — auto-end Pause when window elapses; queue NS-124 resume.
            if GuidancePauseSettings.consumeAutoExpiryIfNeeded() {
                AnalyticsService.shared.trackPauseEnded(reason: "auto_expiry")
                // NS-124 / NS-62 — next widget timeline returns to normal today teaser.
                republishWidgetAfterPause(profile: profile)
            }
            Task {
                // NS-128 — IANA travel sync before refresh (cancel + reschedule once).
                await DailyReminderScheduler.handleTimezoneChangeIfNeeded(
                    profile: profile,
                    apiClient: environment.apiClient,
                    accessToken: environment.authSessionStore.bearerToken
                )
                await DailyReminderScheduler.refreshIfNeeded(profile: profile)
            }
            // NS-65 / NS-139 / NS-71 / NS-124 — re-entry after quiet period or Pause resume.
            evaluateReentry(profile: profile)
        }
        .onAppear {
            // NS-138 — flush widget App Intent analytics queued in App Group.
            _ = AnalyticsService.shared.flushWidgetMarkReceivedPending()
            // Adopt widget 「今日已收」 into local ritual store if App Group is ahead.
            let day = MorningRitualStore.dayKey()
            _ = MorningRitualStore.adoptSharedReceived(dayKey: day)
            // NS-113 — cold open day bind before first Daily paint.
            ensureLocalCalendarDayBound(trigger: .coldOpen)
            guard let profile = onboarded else { return }
            // NS-77 — morning cold/warm open lands on 每日.
            applyColdOpenDaypartIfNeeded()
            if GuidancePauseSettings.consumeAutoExpiryIfNeeded() {
                AnalyticsService.shared.trackPauseEnded(reason: "auto_expiry")
                republishWidgetAfterPause(profile: profile)
            }
            // NS-128 — seed / refresh IANA on cold open.
            Task {
                await DailyReminderScheduler.handleTimezoneChangeIfNeeded(
                    profile: profile,
                    apiClient: environment.apiClient,
                    accessToken: environment.authSessionStore.bearerToken
                )
            }
            evaluateReentry(profile: profile)
        }
        // NS-113 — overnight open session rolls without kill-relaunch.
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            ensureLocalCalendarDayBound(trigger: .calendarDayChanged)
        }
        .onReceive(
            NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)
        ) { _ in
            ensureLocalCalendarDayBound(trigger: .calendarDayChanged)
            // NS-128 — significant time / TZ change → cancel pending + reschedule once.
            if let profile = onboarded {
                Task {
                    await DailyReminderScheduler.handleTimezoneChangeIfNeeded(
                        profile: profile,
                        apiClient: environment.apiClient,
                        accessToken: environment.authSessionStore.bearerToken
                    )
                }
            }
        }
        .sheet(isPresented: $showWelcomeBack, onDismiss: {
            welcomeBackContent = nil
        }) {
            if let content = welcomeBackContent {
                WelcomeBackSheet(
                    content: content,
                    language: preferences.language,
                    onContinue: {
                        handleWelcomeBackContinue()
                    }
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
        .sheet(isPresented: $showLongGap, onDismiss: {
            longGapContent = nil
            lastCardHeadline = nil
            lastCardBody = nil
        }) {
            if let content = longGapContent {
                LongGapReentrySheet(
                    content: content,
                    language: preferences.language,
                    lastCardHeadline: lastCardHeadline,
                    lastCardBody: lastCardBody,
                    onContinue: {
                        handleLongGapContinue()
                    },
                    onOpenLastCard: content.lastAvailableDayKey == nil
                        ? nil
                        : { /* glance sheet is local to LongGapReentrySheet */ }
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
        .sheet(isPresented: $showMidQuiet, onDismiss: {
            if !midQuietDidContinue {
                AnalyticsService.shared.trackMidQuietReentryDismiss()
                // 「稍後」 / drag-dismiss still lands on Daily without nag.
                navigation.selectedTab = .daily
            }
            midQuietContent = nil
            midQuietDidContinue = false
        }) {
            if let content = midQuietContent {
                MidQuietReentrySheet(
                    content: content,
                    language: preferences.language,
                    onContinue: {
                        handleMidQuietContinue()
                    },
                    onDismissLater: {
                        handleMidQuietDismissLater()
                    }
                )
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
            }
        }
        .sheet(isPresented: $showPauseResume, onDismiss: {
            if !pauseResumeDidContinue {
                AnalyticsService.shared.trackPauseResumeDismiss()
                // Optional 「稍後」 / drag-dismiss still lands on Daily without nag.
                navigation.selectedTab = .daily
            }
            pauseResumeContent = nil
            pauseResumeDidContinue = false
        }) {
            if let content = pauseResumeContent {
                PauseResumeSheet(
                    content: content,
                    language: preferences.language,
                    onContinue: {
                        handlePauseResumeContinue()
                    },
                    onDismissLater: {
                        handlePauseResumeDismissLater()
                    }
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
    }

    /// NS-113 — bump bound local day; Daily observes `boundDay` and resets ritual UI.
    private func ensureLocalCalendarDayBound(trigger: LocalCalendarDayStore.RolloverTrigger) {
        _ = localCalendarDay.ensureBound(trigger: trigger)
        didBindLocalDayThisProcess = true
    }

    /// NS-77 / NS-97 — icon open lands on 每日 in morning or evening wind-down window.
    /// Deep links / notification / widget destinations still win.
    private func applyColdOpenDaypartIfNeeded() {
        guard !didApplyColdOpenThisActivation else { return }
        didApplyColdOpenThisActivation = true
        guard let kind = ColdOpenDaypartPolicy.applyDetailed(to: navigation) else { return }
        switch kind {
        case .morning:
            AnalyticsService.shared.trackColdOpenLandedDaily(
                daypart: ColdOpenDaypartPolicy.daypartName(),
                viaNotification: false
            )
        case .evening:
            AnalyticsService.shared.trackEveningColdOpen(
                daypart: ColdOpenDaypartPolicy.daypartName(),
                viaNotification: false
            )
        }
    }

    /// NS-65 / NS-139 / NS-71 / NS-124 — route Pause-resume vs quiet-gap re-entry (never broken-streak chrome).
    ///
    /// While Pause is still active (`isPaused`), do not present a resume sheet.
    private func evaluateReentry(profile: LocalUserProfile) {
        // Keep NS-70 paused UI during an active Pause window — no premature resume.
        guard !GuidancePauseSettings.isPaused else { return }

        let pendingPause = GuidancePauseSettings.showPauseResume
        let band = ReentryPolicy.evaluate(pendingPauseWelcome: pendingPause)
        guard band != .none else { return }

        // Consume one-shot Pause resume when we actually show a sheet.
        if band == .pauseResume {
            _ = GuidancePauseSettings.consumePendingWelcome()
        }

        let todayKey = WelcomeBackPolicy.dayKey()
        let lastOpen = WelcomeBackPolicy.lastDailyOpenDay()
        let silence = ReentryPolicy.silenceDays() ?? {
            switch band {
            case .longGap: return ReentryPolicy.longGapDays
            case .midQuiet: return ReentryPolicy.midQuietMinDays
            default: return ReentryPolicy.shortGapDays
            }
        }()

        let guidance = DailyGuidanceLibrary.guidance(
            profile: profile,
            cachedChart: environment.chart
        )

        switch band {
        case .pauseResume:
            // NS-127 — Pause resume claims this day; consecutive bridge must not also fire.
            MorningConsecutiveBridge.markReentryClaimed(forDay: todayKey)
            presentPauseResume(profile: profile, guidance: guidance, returnDayKey: todayKey)
        case .longGap:
            WelcomeBackPolicy.markShown(forReturnDay: todayKey)
            MorningConsecutiveBridge.markReentryClaimed(forDay: todayKey)
            presentLongGap(
                profile: profile,
                guidance: guidance,
                silenceDays: silence,
                returnDayKey: todayKey,
                lastOpenDayKey: lastOpen
            )
        case .midQuiet:
            WelcomeBackPolicy.markShown(forReturnDay: todayKey)
            MorningConsecutiveBridge.markReentryClaimed(forDay: todayKey)
            presentMidQuiet(
                profile: profile,
                guidance: guidance,
                silenceDays: silence,
                returnDayKey: todayKey
            )
        case .shortGap:
            WelcomeBackPolicy.markShown(forReturnDay: todayKey)
            MorningConsecutiveBridge.markReentryClaimed(forDay: todayKey)
            let content = WelcomeBackCopy.build(
                guidance: guidance,
                quietDays: silence,
                returnDayKey: todayKey,
                language: preferences.language
            )
            welcomeBackContent = content
            showWelcomeBack = true
            AnalyticsService.shared.trackWelcomeBackShown(quietDays: silence)
        case .none:
            break
        }
    }

    private func presentPauseResume(
        profile: LocalUserProfile,
        guidance: DailyGuidance,
        returnDayKey: String
    ) {
        let identity = DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart),
            profile: profile
        )?.summary
            ?? guidance.dayMasterLabelZh
            ?? Brand.appName

        let content = PauseResumeCopy.build(
            identityLine: identity,
            guidance: guidance,
            returnDayKey: returnDayKey,
            language: preferences.language
        )
        pauseResumeDidContinue = false
        pauseResumeContent = content
        showPauseResume = true
        AnalyticsService.shared.trackPauseResumeShown()
    }

    /// NS-124 / NS-62 — after Pause clears, republish widget with normal today face.
    private func republishWidgetAfterPause(profile: LocalUserProfile) {
        let guidance = DailyGuidanceLibrary.guidance(
            profile: profile,
            cachedChart: environment.chart
        )
        let identity = DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart),
            profile: profile
        )?.summary
        WidgetDailyPublisher.publish(
            guidance: guidance,
            identity: identity,
            isPremium: environment.entitlementStore.isPremium,
            isPaused: false,
            isRead: MorningRitualStore.isComplete()
        )
    }

    private func presentLongGap(
        profile: LocalUserProfile,
        guidance: DailyGuidance,
        silenceDays: Int,
        returnDayKey: String,
        lastOpenDayKey: String?
    ) {
        let identity = DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart),
            profile: profile
        )?.summary
            ?? guidance.dayMasterLabelZh
            ?? Brand.appName

        // Prefetch last-available card (single prior day only — not an archive).
        if let lastOpenDayKey,
           let lastDate = Self.date(fromDayKey: lastOpenDayKey),
           lastOpenDayKey != returnDayKey
        {
            let lastGuidance = DailyGuidanceLibrary.guidance(
                for: lastDate,
                profile: profile,
                cachedChart: environment.chart
            )
            lastCardHeadline = lastGuidance.headline
            let body = lastGuidance.body.trimmingCharacters(in: .whitespacesAndNewlines)
            if body.count <= 120 {
                lastCardBody = body.isEmpty ? nil : body
            } else {
                let idx = body.index(body.startIndex, offsetBy: 120)
                lastCardBody = String(body[..<idx]) + "…"
            }
        } else {
            lastCardHeadline = nil
            lastCardBody = nil
        }

        let content = LongGapReentryCopy.build(
            identityLine: identity,
            guidance: guidance,
            silenceDays: silenceDays,
            returnDayKey: returnDayKey,
            lastAvailableDayKey: (lastOpenDayKey != returnDayKey) ? lastOpenDayKey : nil,
            language: preferences.language
        )
        longGapContent = content
        showLongGap = true
        AnalyticsService.shared.trackLongGapReentryShown(silenceDays: silenceDays)
    }

    private func handleWelcomeBackContinue() {
        let quietDays = welcomeBackContent?.quietDays ?? WelcomeBackPolicy.defaultQuietDays
        AnalyticsService.shared.trackWelcomeBackContinue(quietDays: quietDays)
        showWelcomeBack = false
        // One primary CTA → today's daily screen (NS-32).
        navigation.selectedTab = .daily
    }

    private func handleLongGapContinue() {
        let silence = longGapContent?.silenceDays ?? ReentryPolicy.longGapDays
        AnalyticsService.shared.trackLongGapReentryContinue(silenceDays: silence)
        showLongGap = false
        navigation.selectedTab = .daily
    }

    private func presentMidQuiet(
        profile: LocalUserProfile,
        guidance: DailyGuidance,
        silenceDays: Int,
        returnDayKey: String
    ) {
        let identity = DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart),
            profile: profile
        )?.summary
            ?? guidance.dayMasterLabelZh
            ?? Brand.appName

        let content = MidQuietReentryCopy.build(
            identityLine: identity,
            guidance: guidance,
            silenceDays: silenceDays,
            returnDayKey: returnDayKey,
            language: preferences.language
        )
        midQuietDidContinue = false
        midQuietContent = content
        showMidQuiet = true
        AnalyticsService.shared.trackMidQuietReentryShown(silenceDays: silenceDays)
    }

    private func handleMidQuietContinue() {
        midQuietDidContinue = true
        let silence = midQuietContent?.silenceDays ?? ReentryPolicy.midQuietMinDays
        AnalyticsService.shared.trackMidQuietReentryContinue(silenceDays: silence)
        showMidQuiet = false
        navigation.selectedTab = .daily
    }

    private func handleMidQuietDismissLater() {
        // onDismiss will emit mid_quiet_reentry_dismiss once.
        showMidQuiet = false
    }

    private func handlePauseResumeContinue() {
        pauseResumeDidContinue = true
        AnalyticsService.shared.trackPauseResumeContinue()
        showPauseResume = false
        navigation.selectedTab = .daily
    }

    private func handlePauseResumeDismissLater() {
        // onDismiss will emit pause_resume_dismiss once.
        showPauseResume = false
    }

    /// Parse `yyyy-MM-dd` to a noon-safe local date for guidance lookup.
    private static func date(fromDayKey key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var comps = DateComponents()
        comps.year = parts[0]
        comps.month = parts[1]
        comps.day = parts[2]
        comps.hour = 12
        return calendar.date(from: comps)
    }
}

#Preview {
    RootView()
        .environmentObject(
            AppEnvironment(
                stage: .dev,
                apiBaseURL: URL(string: "http://127.0.0.1:8000")!
            )
        )
        .environmentObject(AppNavigationStore())
        .environmentObject(AppPreferencesStore())
        .environmentObject(ActiveProfileStore())
        .environmentObject(LocalCalendarDayStore())
        .modelContainer(for: [LocalUserProfile.self, EveningJournalEntry.self], inMemory: true)
}
