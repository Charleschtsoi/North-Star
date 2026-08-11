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
                bodyText: "加入一位朋友，用八字與紫微一起看你們的相處節奏。社交合盤即將開放。"
            )
            .tabItem { Label("合盤", systemImage: "person.2") }
            .tag(2)
            PlaceholderTabView(
                title: "探索",
                eyebrow: "PHASE 2",
                bodyText: """
                命理學堂即將開放。神煞只是小標籤，十神跟日主才是骨架。\
                \(Brand.appName) 會把傾向與常見代價說清楚，但不會拿喪門、血刃這類名字嚇你。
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
