import SwiftUI
import SwiftData

@main
struct NorthStarApp: App {
    @StateObject private var appEnvironment = AppEnvironment.bootstrap()
    @StateObject private var navigation = AppNavigationStore()
    /// NS-27 — 八字/紫微 selection lives for the app session (not disk).
    @StateObject private var chartSystems = ChartSystemStore()

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            LocalUserProfile.self,
        ])
        // v4: calendarKind / birthTimePrecision / isLeapMonth (NS-22).
        let configuration = ModelConfiguration("northstar-v2", isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appEnvironment)
                .environmentObject(navigation)
                .environmentObject(chartSystems)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    _ = navigation.open(url: url)
                }
        }
        .modelContainer(sharedModelContainer)
    }
}
