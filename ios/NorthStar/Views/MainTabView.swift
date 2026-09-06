import SwiftUI

/// Product Spec §3.2 five-tab shell — 命盤 / 每日 / 合盤 / 探索 / 我的.
///
/// - Explore remains a placeholder in MVP (NS-25).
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

            PlaceholderTabView(
                title: AppTab.match.titleZh,
                eyebrow: "PHASE 1",
                bodyText: "加入一位朋友，用八字與紫微一起看你們的相處節奏。社交合盤即將開放。"
            )
            .tabItem { Label(AppTab.match.titleZh, systemImage: AppTab.match.systemImage) }
            .tag(AppTab.match)

            PlaceholderTabView(
                title: AppTab.explore.titleZh,
                eyebrow: "PHASE 2",
                bodyText: """
                命理學堂即將開放。神煞只是小標籤，十神跟日主才是骨架。\
                \(Brand.appName) 會把傾向與常見代價說清楚，但不會拿喪門、血刃這類名字嚇你。
                """
            )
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
