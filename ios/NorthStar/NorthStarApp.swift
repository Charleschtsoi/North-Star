import SwiftUI
import SwiftData

@main
struct NorthStarApp: App {
    @StateObject private var appEnvironment = AppEnvironment.bootstrap()

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            LocalUserProfile.self,
        ])
        // v3: cachedNatalJSON for offline 八字 (NS-72); avoids migrate crash vs older stores.
        let configuration = ModelConfiguration("northstar-v1", isStoredInMemoryOnly: false)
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
