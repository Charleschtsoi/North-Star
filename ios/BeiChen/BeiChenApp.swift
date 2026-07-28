import SwiftUI
import SwiftData

@main
struct BeiChenApp: App {
    @StateObject private var appEnvironment = AppEnvironment.bootstrap()

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            LocalUserProfile.self,
        ])
        let configuration = ModelConfiguration(isStoredInMemoryOnly: false)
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
