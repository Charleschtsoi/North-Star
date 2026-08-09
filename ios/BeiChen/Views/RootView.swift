import SwiftUI
import SwiftData

struct RootView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Query private var profiles: [LocalUserProfile]

    private var onboarded: LocalUserProfile? {
        profiles.first(where: \.hasCompletedOnboarding)
    }

    var body: some View {
        Group {
            if onboarded != nil {
                ChartHomeView()
            } else {
                OnboardingView()
            }
        }
        .preferredColorScheme(.dark)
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
        .modelContainer(for: LocalUserProfile.self, inMemory: true)
}
