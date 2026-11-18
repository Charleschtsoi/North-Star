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
            // NS-113 — rebind Daily when the local calendar day advanced while backgrounded.
            ensureLocalCalendarDayBound(trigger: didBindLocalDayThisProcess ? .foreground : .coldOpen)
            guard let profile = onboarded else { return }
            // NS-77 — morning cold/warm open lands on 每日 (before re-entry sheets).
            applyColdOpenDaypartIfNeeded()
            // NS-70 — auto-end Pause when window elapses; queue kind welcome.
            if GuidancePauseSettings.consumeAutoExpiryIfNeeded() {
                AnalyticsService.shared.trackPauseEnded(reason: "auto_expiry")
            }
            Task {
                await DailyReminderScheduler.refreshIfNeeded(profile: profile)
            }
            // NS-65 / NS-70 / NS-71 — re-entry after quiet period or Pause resume.
            evaluateReentry(profile: profile)
        }
        .onAppear {
            // NS-113 — cold open day bind before first Daily paint.
            ensureLocalCalendarDayBound(trigger: .coldOpen)
            guard let profile = onboarded else { return }
            // NS-77 — morning cold/warm open lands on 每日.
            applyColdOpenDaypartIfNeeded()
            if GuidancePauseSettings.consumeAutoExpiryIfNeeded() {
                AnalyticsService.shared.trackPauseEnded(reason: "auto_expiry")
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

    /// NS-65 / NS-70 / NS-71 — route short vs long quiet-gap re-entry (never broken-streak chrome).
    private func evaluateReentry(profile: LocalUserProfile) {
        // Peek Pause flag so long-gap preference can win before consume.
        let pendingPause = GuidancePauseSettings.pendingWelcomeAfterPause
        let band = ReentryPolicy.evaluate(pendingPauseWelcome: pendingPause)
        guard band != .none else { return }

        // Consume one-shot Pause welcome when we actually show a sheet.
        _ = GuidancePauseSettings.consumePendingWelcome()

        let todayKey = WelcomeBackPolicy.dayKey()
        let lastOpen = WelcomeBackPolicy.lastDailyOpenDay()
        let silence = ReentryPolicy.silenceDays()
            ?? (pendingPause ? ReentryPolicy.shortGapDays : ReentryPolicy.longGapDays)

        let guidance = DailyGuidanceLibrary.guidance(
            profile: profile,
            cachedChart: environment.chart
        )
        WelcomeBackPolicy.markShown(forReturnDay: todayKey)

        switch band {
        case .longGap:
            presentLongGap(
                profile: profile,
                guidance: guidance,
                silenceDays: silence,
                returnDayKey: todayKey,
                lastOpenDayKey: lastOpen
            )
        case .shortGap:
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
