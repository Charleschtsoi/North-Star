import SwiftUI
import SwiftData
import UIKit
import UserNotifications

/// Forwards APNs device-token callbacks + mute actions (NS-34 / NS-61).
@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        PushNotificationService.registerEthicalCategories()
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

    /// NS-61 — mute 24h / 7d from notification actions.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let action = response.actionIdentifier
        Task { @MainActor in
            let env = AppEnvironment.bootstrap()
            await PushNotificationService.handleNotificationAction(
                identifier: action,
                apiClient: env.apiClient,
                accessToken: env.authSessionStore.bearerToken
            )
            completionHandler()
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
    /// NS-69 — Explore ↔ 命盤 contextual handoff (session-scoped).
    @StateObject private var chartExploreHandoff = ChartExploreHandoffStore()
    @StateObject private var preferences = AppPreferencesStore()
    @StateObject private var activeProfileStore = ActiveProfileStore()

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            LocalUserProfile.self,
            EveningJournalEntry.self, // NS-66 — private evening journal
        ])
        // v5: EveningJournalEntry (NS-66). Prior: calendarKind / birthTimePrecision / isLeapMonth (NS-22).
        let configuration = ModelConfiguration("northstar-v5", isStoredInMemoryOnly: false)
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
                .environmentObject(chartExploreHandoff)
                .environmentObject(preferences)
                .environmentObject(activeProfileStore)
                .preferredColorScheme(preferences.appearance.colorScheme)
                .onAppear {
                    // NS-50 — Mixpanel (token) + console in DEBUG.
                    AnalyticsService.bootstrap(stage: appEnvironment.stage.rawValue)
                }
                .onOpenURL { url in
                    // NS-62 — widget tap analytics before routing to Daily.
                    if WidgetDeepLink.isWidgetSource(url) {
                        AnalyticsService.shared.trackWidgetTap()
                    }
                    // NS-77 — `open` marks external destination so morning daypart
                    // land yields to notification / widget / universal-link routes.
                    _ = navigation.open(url: url)
                }
        }
        .modelContainer(sharedModelContainer)
    }
}
