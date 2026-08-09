import Foundation
import UserNotifications

/// Local morning reminder (NS-34 / NS-61 slice) — no APNs server required.
enum DailyReminderScheduler {
    static let notificationID = "beichen.daily.morning"
    private static let enabledKey = "beichen.daily.remindersEnabled"

    static var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: enabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    static func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    static func scheduleMorningReminder(profile: LocalUserProfile, hour: Int = 8, minute: Int = 0) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])

        guard isEnabled else { return }

        let content = UNMutableNotificationContent()
        content.title = "北辰 · 今日指引"
        content.body = DailyGuidanceLibrary.notificationBody(profile: profile)
        content.sound = .default

        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(identifier: notificationID, content: content, trigger: trigger)
        try? await center.add(request)
    }

    static func disable() {
        isEnabled = false
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [notificationID])
    }
}
