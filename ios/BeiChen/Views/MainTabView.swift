import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            DailyHomeView()
                .tabItem {
                    Label("每日", systemImage: "sun.min")
                }
            ChartHomeView()
                .tabItem {
                    Label("命盤", systemImage: "circle.grid.3x3")
                }
            ProfileView()
                .tabItem {
                    Label("我的", systemImage: "person")
                }
        }
        .tint(Color.beichenCinnabar)
        .preferredColorScheme(.dark)
    }
}
