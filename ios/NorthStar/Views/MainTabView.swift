import SwiftUI

/// Product Spec §3.2 five-tab shell — 命盤 / 每日 / 合盤 / 探索 / 我的.
///
/// - Explore hosts AI Q&A chat (NS-44); glossary remains Phase 2 follow-up.
/// - Selected tab persists across relaunch via `AppNavigationStore`.
/// - Deep links (`northstar://tab/…`) update selection through the same store.
struct MainTabView: View {
    @EnvironmentObject private var navigation: AppNavigationStore
    @EnvironmentObject private var preferences: AppPreferencesStore

    var body: some View {
        TabView(selection: $navigation.selectedTab) {
            ChartHomeView()
                .tabItem { Label(AppTab.charts.titleZh, systemImage: AppTab.charts.systemImage) }
                .tag(AppTab.charts)

            DailyHomeView()
                .tabItem { Label(AppTab.daily.titleZh, systemImage: AppTab.daily.systemImage) }
                .tag(AppTab.daily)

            MatchHomeView()
                .tabItem { Label(AppTab.match.titleZh, systemImage: AppTab.match.systemImage) }
                .tag(AppTab.match)

            ExploreHomeView()
                .tabItem { Label(AppTab.explore.titleZh, systemImage: AppTab.explore.systemImage) }
                .tag(AppTab.explore)

            ProfileView()
                .tabItem { Label(AppTab.profile.titleZh, systemImage: AppTab.profile.systemImage) }
                .tag(AppTab.profile)
        }
        .tint(Color.northStarCinnabar)
        .preferredColorScheme(preferences.appearance.colorScheme)
        .onAppear {
            InkTabBarAppearance.apply()
        }
    }
}
