import SwiftUI
import SwiftData

@main
struct NorthStarApp: App {
    @StateObject private var appEnvironment = AppEnvironment.bootstrap()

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
                .preferredColorScheme(.dark)
        }
        .modelContainer(sharedModelContainer)
    }
}
