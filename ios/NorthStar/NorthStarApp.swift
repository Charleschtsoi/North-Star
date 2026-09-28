import SwiftUI
import SwiftData
import UIKit

/// Forwards APNs device-token callbacks into `PushNotificationService` (NS-34).
@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        return true
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        Task { @MainActor in
            PushNotificationService.didRegister(deviceToken: deviceToken)
        }
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        Task { @MainActor in
            PushNotificationService.didFailToRegister(error: error)
        }
    }
}

@main
struct NorthStarApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var appEnvironment = AppEnvironment.bootstrap()
    @StateObject private var navigation = AppNavigationStore()
    /// NS-27 — 八字/紫微 selection lives for the app session (not disk).
    @StateObject private var chartSystems = ChartSystemStore()
    @StateObject private var preferences = AppPreferencesStore()
    @StateObject private var activeProfileStore = ActiveProfileStore()

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            LocalUserProfile.self,
        ])
        // v4: calendarKind / birthTimePrecision / isLeapMonth (NS-22).
        let configuration = ModelConfiguration("northstar-v3", isStoredInMemoryOnly: false)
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
                .environmentObject(appEnvironment.entitlementStore)
                .environmentObject(navigation)
                .environmentObject(chartSystems)
                .environmentObject(preferences)
                .environmentObject(activeProfileStore)
                .preferredColorScheme(preferences.appearance.colorScheme)
                .onAppear {
                    // NS-50 — Mixpanel (token) + console in DEBUG.
                    AnalyticsService.bootstrap(stage: appEnvironment.stage.rawValue)
                }
                .onOpenURL { url in
                    _ = navigation.open(url: url)
                }
        }
        .modelContainer(sharedModelContainer)
    }
}
