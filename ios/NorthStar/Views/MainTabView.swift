import SwiftUI
import UIKit

/// Product Spec §3.2 five-tab shell — Daily first (Co-Star habit loop).
struct MainTabView: View {
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            DailyHomeView()
                .tabItem { Label("每日", systemImage: "sun.min") }
                .tag(0)
            ChartHomeView()
                .tabItem { Label("命盤", systemImage: "square.grid.3x3") }
                .tag(1)
            PlaceholderTabView(
                title: "合盤",
                eyebrow: "PHASE 1",
                bodyText: "加入一位朋友，用八字與紫微一起看關係節奏。社交合盤即將開放。"
            )
            .tabItem { Label("合盤", systemImage: "person.2") }
            .tag(2)
            PlaceholderTabView(
                title: "探索",
                eyebrow: "PHASE 2",
                bodyText: """
                命理學堂即將開放。先記一件事：神煞是輔助標籤，不是恐懼清單——\
                \(Brand.appName) 不會用喪門、血刃這類災煞恐嚇你。十神與日主才是骨架。
                """
            )
            .tabItem { Label("探索", systemImage: "sparkles") }
            .tag(3)
            ProfileView()
                .tabItem { Label("我的", systemImage: "person") }
                .tag(4)
        }
        .tint(Color.northStarCinnabar)
        .preferredColorScheme(.dark)
        .onAppear {
            let appearance = UITabBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = UIColor(Color.northStarVoid)
            UITabBar.appearance().standardAppearance = appearance
            UITabBar.appearance().scrollEdgeAppearance = appearance
        }
    }
}
