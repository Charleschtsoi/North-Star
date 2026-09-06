import SwiftUI
import SwiftData

struct RootView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var preferences: AppPreferencesStore
    @EnvironmentObject private var activeProfileStore: ActiveProfileStore
    @Environment(\.scenePhase) private var scenePhase
    @Query private var profiles: [LocalUserProfile]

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
        }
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
        .modelContainer(for: LocalUserProfile.self, inMemory: true)
}
