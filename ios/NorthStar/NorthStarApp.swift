import SwiftUI
import SwiftData

@main
struct NorthStarApp: App {
    @StateObject private var appEnvironment = AppEnvironment.bootstrap()
    @StateObject private var navigation = AppNavigationStore()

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
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    _ = navigation.open(url: url)
                }
        }
        .modelContainer(sharedModelContainer)
    }
}
