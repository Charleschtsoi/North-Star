import Foundation
import UserNotifications

/// Morning reminder (NS-34 / NS-61) — local 08:00 + optional APNs via `PushNotificationService`.
enum DailyReminderScheduler {
    static let defaultHour = 8
    static let notificationID = "northstar.daily.morning"
    private static let enabledKey = "northstar.daily.remindersEnabled"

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

    static func scheduleMorningReminder(profile: LocalUserProfile, hour: Int = defaultHour, minute: Int = 0) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])

        guard isEnabled else { return }
        // Also request APNs so backend can deliver personalized copy after the daily batch.
        await MainActor.run { PushNotificationService.registerForRemoteNotifications() }

        // Schedule the next morning with that day's BaZi line; refresh on foreground (NS-75).
        let nextFire = nextMorning(hour: hour, minute: minute)
        let content = UNMutableNotificationContent()
        content.title = "\(Brand.appName) · 今天這一句"
        content.body = DailyGuidanceLibrary.notificationBody(for: nextFire, profile: profile, record: true)
        content.sound = .default
        content.userInfo = ["northstar_day": dayKey(nextFire)]

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: nextFire)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(identifier: notificationID, content: content, trigger: trigger)
        try? await center.add(request)
    }

    /// Call on app foreground so the pending body tracks 流日.
    static func refreshIfNeeded(profile: LocalUserProfile) async {
        guard isEnabled else { return }
        await scheduleMorningReminder(profile: profile)
    }

    private static func nextMorning(hour: Int, minute: Int, from date: Date = .now) -> Date {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: date)
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        let todayFire = cal.date(from: comps) ?? date
        if todayFire > date { return todayFire }
        return cal.date(byAdding: .day, value: 1, to: todayFire) ?? todayFire.addingTimeInterval(86400)
    }

    private static func dayKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    static func disable() {
        isEnabled = false
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [notificationID])
    }
}
