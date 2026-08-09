import SwiftUI
import SwiftData

@main
struct BeiChenApp: App {
    @StateObject private var appEnvironment = AppEnvironment.bootstrap()

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            LocalUserProfile.self,
        ])
        // New store name after NS-22 birth fields (avoids crash vs 0.1.0 scaffold).
        let configuration = ModelConfiguration("beichen-v2", isStoredInMemoryOnly: false)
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
