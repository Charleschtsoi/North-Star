import SwiftUI
import SwiftData

struct RootView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var preferences: AppPreferencesStore
    @EnvironmentObject private var activeProfileStore: ActiveProfileStore
    @EnvironmentObject private var navigation: AppNavigationStore
    @Environment(\.scenePhase) private var scenePhase
    @Query private var profiles: [LocalUserProfile]

    @State private var welcomeBackContent: WelcomeBackContent?
    @State private var showWelcomeBack = false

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
            guard phase == .active, let profile = onboarded else { return }
            Task {
                await DailyReminderScheduler.refreshIfNeeded(profile: profile)
            }
            // NS-65 — kind welcome-back after quiet period (once per return day).
            evaluateWelcomeBack(profile: profile)
        }
        .onAppear {
            guard let profile = onboarded else { return }
            evaluateWelcomeBack(profile: profile)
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
    }

    /// NS-65 — detect quiet `daily_open` gap and present catch-up sheet once.
    private func evaluateWelcomeBack(profile: LocalUserProfile) {
        guard WelcomeBackPolicy.evaluate() else { return }
        let todayKey = WelcomeBackPolicy.dayKey()
        let lastOpen = WelcomeBackPolicy.lastDailyOpenDay() ?? todayKey
        let quietDays = WelcomeBackPolicy.daysBetween(
            lastOpenDayKey: lastOpen,
            todayKey: todayKey
        ) ?? WelcomeBackPolicy.defaultQuietDays

        let guidance = DailyGuidanceLibrary.guidance(
            profile: profile,
            cachedChart: environment.chart
        )
        let content = WelcomeBackCopy.build(
            guidance: guidance,
            quietDays: quietDays,
            returnDayKey: todayKey,
            language: preferences.language
        )
        WelcomeBackPolicy.markShown(forReturnDay: todayKey)
        welcomeBackContent = content
        showWelcomeBack = true
        AnalyticsService.shared.trackWelcomeBackShown(quietDays: quietDays)
    }

    private func handleWelcomeBackContinue() {
        let quietDays = welcomeBackContent?.quietDays ?? WelcomeBackPolicy.defaultQuietDays
        AnalyticsService.shared.trackWelcomeBackContinue(quietDays: quietDays)
        showWelcomeBack = false
        // One primary CTA → today's daily screen (NS-32).
        navigation.selectedTab = .daily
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
        .modelContainer(for: [LocalUserProfile.self, EveningJournalEntry.self], inMemory: true)
}
