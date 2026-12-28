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
    /// NS-101 — default tap opens 每日 with 「今日一句」 payload_source (never paywall).
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let action = response.actionIdentifier
        let userInfo = response.notification.request.content.userInfo
        let categoryId = response.notification.request.content.categoryIdentifier
        Task { @MainActor in
            let env = AppEnvironment.bootstrap()
            // NS-153 — dismissed reactivation touch (e.g. 節氣) → quiet streak (not morning).
            if ReactivationQuietSettings.isReactivationDismiss(
                actionIdentifier: action,
                userInfo: userInfo,
                categoryIdentifier: categoryId
            ) {
                let touchId = (userInfo["term_id"] as? String)
                    ?? (userInfo["northstar_day"] as? String)
                    ?? (userInfo["reading_date"] as? String)
                    ?? "reactivation-\(ReactivationQuietSettings.TouchType.jieqiReinvite.rawValue)"
                let result = ReactivationQuietSettings.recordIgnore(touchId: touchId)
                if !result.alreadyCounted {
                    AnalyticsService.shared.trackReactivationIgnoreCount(streak: result.streak)
                }
                if result.enteredQuiet, !result.alreadyCounted {
                    AnalyticsService.shared.trackReactivationQuietEntered(streak: result.streak)
                    DailyReminderScheduler.cancelPendingReactivationForQuiet()
                    await PushNotificationService.syncReactivationQuiet(
                        apiClient: env.apiClient,
                        accessToken: env.authSessionStore.bearerToken,
                        quietActive: true,
                        ignoreStreak: result.streak,
                        signal: "dismissed",
                        touchId: touchId
                    )
                }
                completionHandler()
                return
            }
            // NS-114 — dismissed morning nudge counts toward ignore streak / cooldown.
            if PushCooldownSettings.isMorningDismiss(
                actionIdentifier: action,
                userInfo: userInfo,
                categoryIdentifier: categoryId
            ) {
                let day = (userInfo["northstar_day"] as? String)
                    ?? (userInfo["reading_date"] as? String)
                    ?? PushCooldownSettings.dayKey()
                let result = PushCooldownSettings.recordIgnore(dayKey: day)
                if !result.alreadyCounted {
                    AnalyticsService.shared.trackPushIgnoreStreak(streak: result.streak)
                }
                if result.enteredCooldown, !result.alreadyCounted {
                    AnalyticsService.shared.trackPushCooldownEntered(streak: result.streak)
                    DailyReminderScheduler.cancelPendingMorningForCooldown()
                    await PushNotificationService.syncPushCooldown(
                        apiClient: env.apiClient,
                        accessToken: env.authSessionStore.bearerToken,
                        cooldownActive: true,
                        morningIgnoreStreak: result.streak,
                        signal: "dismissed",
                        dayKey: day
                    )
                }
                completionHandler()
                return
            }
            await PushNotificationService.handleNotificationAction(
                identifier: action,
                apiClient: env.apiClient,
                accessToken: env.authSessionStore.bearerToken,
                profile: nil,
                notificationBody: response.notification.request.content.body
            )
            // Mute / morning snooze / evening skip / snooze stay quiet — no Daily open forced.
            let isMute = action == PushCadenceSettings.mute24hActionId
                || action == PushCadenceSettings.mute7dActionId
            let isMorningSnooze = action == PushCadenceSettings.morningSnoozeActionId
            let isEveningExit = action == PushCadenceSettings.eveningSnoozeActionId
                || action == PushCadenceSettings.eveningSkipActionId
            // Default tap or evening open → Daily with jin_yi_ju contract.
            if !isMute, !isMorningSnooze, !isEveningExit {
                let day = (userInfo["northstar_day"] as? String)
                    ?? (userInfo["reading_date"] as? String)
                let source = (userInfo["payload_source"] as? String)
                    ?? PushPayloadBuilder.payloadSource
                let slot = (userInfo["slot"] as? String) ?? "morning"
                PushPayloadBuilder.PendingOpen.store(payloadSource: source, day: day)
                AnalyticsService.shared.trackPushTapped(
                    dayKey: day,
                    slot: slot,
                    payloadSource: source
                )
                // NS-152 — open from 「節氣新氣」 Passive push.
                if slot == "jieqi_reinvite" {
                    let termId = userInfo["term_id"] as? String
                    AnalyticsService.shared.trackJieQiReinviteOpened(
                        termId: termId,
                        source: "push"
                    )
                    // NS-153 — opening a reactivation touch exits quiet (no backlog blast).
                    let exitedQuiet = ReactivationQuietSettings.recordMeaningfulOpen(
                        reason: .dailyOpen
                    )
                    if exitedQuiet {
                        AnalyticsService.shared.trackReactivationQuietExited(reason: "daily_open")
                        await PushNotificationService.syncReactivationQuiet(
                            apiClient: env.apiClient,
                            accessToken: env.authSessionStore.bearerToken,
                            quietActive: false,
                            ignoreStreak: 0,
                            signal: "daily_open",
                            touchId: termId
                        )
                    }
                }
                // Opening from push is engagement — resets ignore streak / cooldown.
                if MorningPushSuppression.isMorningDailyNudge(
                    userInfo: userInfo,
                    categoryIdentifier: categoryId
                ) {
                    let exited = PushCooldownSettings.noteMeaningfulOpen(reason: .dailyOpen)
                    if exited {
                        AnalyticsService.shared.trackPushCooldownExited(reason: "daily_open")
                        await PushNotificationService.syncPushCooldown(
                            apiClient: env.apiClient,
                            accessToken: env.authSessionStore.bearerToken,
                            cooldownActive: false,
                            morningIgnoreStreak: 0,
                            signal: "daily_open",
                            dayKey: day ?? PushCooldownSettings.dayKey()
                        )
                    }
                }
                NotificationCenter.default.post(
                    name: PushPayloadBuilder.openDailyNotification,
                    object: PushPayloadBuilder.deepLinkURL(dayKey: day)
                )
            }
            completionHandler()
        }
    }

    /// NS-100 — suppress redundant morning Daily banner while the app is foreground.
    ///
    /// Unrelated critical system alerts are none in MVP; evening wind-down still presents.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let content = notification.request.content
        let suppress = MorningPushSuppression.shouldSuppressForegroundBanner(
            userInfo: content.userInfo,
            categoryIdentifier: content.categoryIdentifier
        )
        let day = (content.userInfo["northstar_day"] as? String)
            ?? (content.userInfo["reading_date"] as? String)
            ?? MorningPushSuppression.dayKey()
        if suppress {
            AnalyticsService.shared.trackPushMorningSuppressedForeground(dayKey: day)
            completionHandler([])
            return
        }
        // Morning delivered while foreground (rare — only if not classified as suppress).
        if MorningPushSuppression.isMorningDailyNudge(
            userInfo: content.userInfo,
            categoryIdentifier: content.categoryIdentifier
        ) {
            AnalyticsService.shared.trackPushMorningSent(dayKey: day, channel: "foreground_present")
            // NS-143 — snooze follow-up delivered (Passive; same ritual day).
            if MorningSnoozeStore.isSnoozePayload(userInfo: content.userInfo) {
                MorningSnoozeStore.markDelivered(dayKey: day)
                AnalyticsService.shared.trackPushSnoozeDelivered(dayKey: day)
            }
        }
        if #available(iOS 14.0, *) {
            completionHandler([.banner, .sound])
        } else {
            completionHandler([.alert, .sound])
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
    /// NS-113 — in-app Daily day-bound freshness (midnight / foreground rollover).
    @StateObject private var localCalendarDay = LocalCalendarDayStore(trackColdOpenIfNeeded: true)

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
                .environmentObject(localCalendarDay)
                .preferredColorScheme(preferences.appearance.colorScheme)
                .onAppear {
                    // NS-50 — Mixpanel (token) + console in DEBUG.
                    AnalyticsService.bootstrap(stage: appEnvironment.stage.rawValue)
                }
                .onOpenURL { url in
                    // NS-62 / NS-110 — widget tap analytics before routing to Daily.
                    if WidgetDeepLink.isWidgetSource(url) {
                        AnalyticsService.shared.trackWidgetTap()
                    }
                    // NS-101 — push deep link carries payload_source=jin_yi_ju.
                    if PushPayloadBuilder.isPushSource(url) {
                        let source = PushPayloadBuilder.payloadSource(from: url)
                            ?? PushPayloadBuilder.payloadSource
                        PushPayloadBuilder.PendingOpen.store(payloadSource: source, day: nil)
                    }
                    // NS-77 — `open` marks external destination so morning daypart
                    // land yields to notification / widget / universal-link routes.
                    let opened = navigation.open(url: url)
                    // NS-110 — fallthrough to non-Daily is a contract miss.
                    if WidgetDeepLink.isWidgetSource(url),
                       (!opened || navigation.selectedTab != .daily) {
                        AnalyticsService.shared.trackWidgetDeeplinkMiss(
                            reason: opened ? "non_daily_tab" : "unresolved_url"
                        )
                    }
                }
                .onReceive(
                    NotificationCenter.default.publisher(for: PushPayloadBuilder.openDailyNotification)
                ) { note in
                    let url = (note.object as? URL) ?? PushPayloadBuilder.deepLinkURL()
                    _ = navigation.open(url: url)
                }
        }
        .modelContainer(sharedModelContainer)
    }
}
