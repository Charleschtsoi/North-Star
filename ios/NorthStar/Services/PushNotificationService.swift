import Foundation
import UIKit
import UserNotifications

/// APNs registration + ethical cadence sync (NS-34 / NS-61 / NS-87 / NS-128).
///
/// Local `DailyReminderScheduler` schedules the user-chosen morning ritual
/// clock (default 08:00) plus optional evening; this service registers the
/// device token and notification actions (mute 24h / mute 7d) with the backend.
/// NS-128 persists IANA `timezone` (not raw offset) on `/push/device` so quiet
/// hours evaluate at send time in the traveler's current zone.
@MainActor
enum PushNotificationService {
    private static let tokenDefaultsKey = "northstar.push.apnsTokenHex"
    private static let environmentDefaultsKey = "northstar.push.apnsEnvironment"

    /// Hex-encoded APNs device token, if received from the system.
    static var apnsTokenHex: String? {
        get { UserDefaults.standard.string(forKey: tokenDefaultsKey) }
        set { UserDefaults.standard.set(newValue, forKey: tokenDefaultsKey) }
    }

    /// Register UNNotificationCategory for mute + morning snooze + evening exits (call at launch).
    static func registerEthicalCategories() {
        let mute24 = UNNotificationAction(
            identifier: PushCadenceSettings.mute24hActionId,
            title: "靜音 24 小時",
            options: []
        )
        let mute7 = UNNotificationAction(
            identifier: PushCadenceSettings.mute7dActionId,
            title: "靜音 7 天",
            options: []
        )
        // NS-143 — agency same-day defer (not mute / not Pause).
        let morningSnooze = UNNotificationAction(
            identifier: PushCadenceSettings.morningSnoozeActionId,
            title: MorningSnoozeCopy.actionZh,
            options: []
        )
        let category = UNNotificationCategory(
            identifier: PushCadenceSettings.categoryId,
            actions: [morningSnooze, mute24, mute7],
            intentIdentifiers: [],
            options: []
        )
        // NS-111 — Buffy-style evening exits: open / snooze once / skip tonight.
        let eveningOpen = UNNotificationAction(
            identifier: PushCadenceSettings.eveningOpenActionId,
            title: "打開收心",
            options: [.foreground]
        )
        let eveningSnooze = UNNotificationAction(
            identifier: PushCadenceSettings.eveningSnoozeActionId,
            title: EveningCompleteCopy.snoozeActionZh,
            options: []
        )
        let eveningSkip = UNNotificationAction(
            identifier: PushCadenceSettings.eveningSkipActionId,
            title: EveningCompleteCopy.skipActionZh,
            options: []
        )
        let eveningCategory = UNNotificationCategory(
            identifier: PushCadenceSettings.eveningCategoryId,
            actions: [eveningOpen, eveningSnooze, eveningSkip],
            intentIdentifiers: [],
            options: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([category, eveningCategory])
    }

    /// Ask iOS for a remote notification token (`registerForRemoteNotifications`).
    static func registerForRemoteNotifications() {
        UIApplication.shared.registerForRemoteNotifications()
    }

    /// Persist token bytes from `didRegisterForRemoteNotificationsWithDeviceToken`.
    static func didRegister(deviceToken: Data) {
        let hex = deviceToken.map { String(format: "%02x", $0) }.joined()
        apnsTokenHex = hex
#if DEBUG
        UserDefaults.standard.set("sandbox", forKey: environmentDefaultsKey)
#else
        UserDefaults.standard.set("production", forKey: environmentDefaultsKey)
#endif
    }

    static func didFailToRegister(error: Error) {
        // Soft-fail: local morning ritual reminder still works without APNs.
        NSLog("APNs registration failed: \(error.localizedDescription)")
    }

    /// Opt-in path used by onboarding + Profile — requests permission, registers
    /// for APNs, and upserts `/push/device` when a session token exists.
    static func enableRemotePush(
        apiClient: APIClient,
        accessToken: String?,
        timezone: String = TimeZone.current.identifier
    ) async {
        registerEthicalCategories()
        registerForRemoteNotifications()
        // NS-50 — push opt-in (Product Spec §9 opt-in rate).
        AnalyticsService.shared.trackPushOptIn(granted: true)
        await syncDeviceRegistration(
            apiClient: apiClient,
            accessToken: accessToken,
            dailyPushEnabled: true,
            timezone: timezone
        )
        await syncCadencePreferences(apiClient: apiClient, accessToken: accessToken)
    }

    /// Profile toggle off — keep token, mark preference disabled on backend.
    static func disableRemotePush(
        apiClient: APIClient,
        accessToken: String?,
        reason: String? = nil
    ) async {
        AnalyticsService.shared.trackPushOptOut(reason: reason)
        guard let accessToken, let token = apnsTokenHex, !token.isEmpty else { return }
        do {
            _ = try await apiClient.updatePushPreferences(
                accessToken: accessToken,
                dailyPushEnabled: false,
                eveningWindDownEnabled: nil,
                quietHoursStart: nil,
                quietHoursEnd: nil,
                morningSendTime: nil,
                optOutReason: reason
            )
        } catch {
            NSLog("Push preference sync failed: \(error.localizedDescription)")
        }
        _ = token
    }

    /// Upload `apns_token` to `PUT /push/device` when we have both token + JWT.
    static func syncDeviceRegistration(
        apiClient: APIClient,
        accessToken: String?,
        dailyPushEnabled: Bool,
        timezone: String = TimeZone.current.identifier
    ) async {
        guard let accessToken else { return }
        guard let apnsToken = apnsTokenHex, apnsToken.count >= 8 else {
            registerForRemoteNotifications()
            return
        }
        // NS-128 — prefer stored high-confidence IANA over a raw device offset.
        let resolved = UserLocalTime.resolve(timezone)
        let iana = UserLocalTime.storedIANA() ?? resolved.iana
        let environment = UserDefaults.standard.string(forKey: environmentDefaultsKey) ?? "sandbox"
        let body = DeviceRegistrationRequest(
            apnsToken: apnsToken,
            timezone: iana,
            environment: environment,
            dailyPushEnabled: dailyPushEnabled
        )
        do {
            _ = try await apiClient.registerPushDevice(body, accessToken: accessToken)
        } catch {
            NSLog("PUT /push/device failed: \(error.localizedDescription)")
        }
    }

    /// NS-128 — refresh server `timezone` after a travel / IANA change.
    static func syncTimezoneIANA(
        _ iana: String,
        apiClient: APIClient,
        accessToken: String?,
        dailyPushEnabled: Bool
    ) async {
        let resolved = UserLocalTime.resolve(iana)
        guard resolved.confidence == .high else { return }
        await syncDeviceRegistration(
            apiClient: apiClient,
            accessToken: accessToken,
            dailyPushEnabled: dailyPushEnabled,
            timezone: resolved.iana
        )
    }

    /// Sync quiet hours + evening wind-down + morning ritual clock to `PATCH /push/preferences`.
    static func syncCadencePreferences(
        apiClient: APIClient,
        accessToken: String?
    ) async {
        guard let accessToken else { return }
        let start = String(format: "%02d:00", PushCadenceSettings.quietHoursStartHour)
        let end = String(format: "%02d:00", PushCadenceSettings.quietHoursEndHour)
        do {
            _ = try await apiClient.updatePushPreferences(
                accessToken: accessToken,
                dailyPushEnabled: nil,
                eveningWindDownEnabled: PushCadenceSettings.eveningWindDownEnabled,
                quietHoursStart: start,
                quietHoursEnd: end,
                morningSendTime: PushCadenceSettings.morningSendTimeAPI,
                optOutReason: nil,
                firstGuidanceEligibleAt: PostAllowConfirm.firstGuidanceEligibleAtISO()
            )
        } catch {
            NSLog("Push cadence sync failed: \(error.localizedDescription)")
        }
    }

    /// NS-156 — sync first-guidance eligible-at so remote APNs honors ritual deferral.
    static func syncFirstGuidanceEligibleAt(
        apiClient: APIClient,
        accessToken: String?
    ) async {
        guard let accessToken else { return }
        guard let iso = PostAllowConfirm.firstGuidanceEligibleAtISO() else { return }
        do {
            _ = try await apiClient.updatePushPreferences(
                accessToken: accessToken,
                dailyPushEnabled: nil,
                eveningWindDownEnabled: nil,
                quietHoursStart: nil,
                quietHoursEnd: nil,
                morningSendTime: nil,
                optOutReason: nil,
                firstGuidanceEligibleAt: iso
            )
        } catch {
            NSLog("Push first_guidance_eligible_at sync failed: \(error.localizedDescription)")
        }
    }

    /// Handle mute (NS-61) + morning snooze (NS-143) + evening snooze/skip (NS-111).
    static func handleNotificationAction(
        identifier: String,
        apiClient: APIClient,
        accessToken: String?,
        profile: LocalUserProfile? = nil,
        notificationBody: String? = nil
    ) async {
        switch identifier {
        case PushCadenceSettings.mute24hActionId:
            PushCadenceSettings.applyMute24h()
            AnalyticsService.shared.trackPushMute24h()
            await postMute(duration: "24h", apiClient: apiClient, accessToken: accessToken)
        case PushCadenceSettings.mute7dActionId:
            PushCadenceSettings.applyMute7d()
            AnalyticsService.shared.trackPushMute(duration: "7d")
            await postMute(duration: "7d", apiClient: apiClient, accessToken: accessToken)
        case PushCadenceSettings.morningSnoozeActionId:
            // NS-143 — quiet exit; no Daily open forced.
            _ = await DailyReminderScheduler.snoozeMorningOnce(
                profile: profile,
                bodyFallback: notificationBody
            )
        case PushCadenceSettings.eveningSnoozeActionId:
            await DailyReminderScheduler.snoozeEveningWindDownOnce(
                profile: profile,
                bodyFallback: notificationBody
            )
        case PushCadenceSettings.eveningSkipActionId:
            await DailyReminderScheduler.skipEveningWindDownTonight()
        default:
            break
        }
    }

    private static func postMute(
        duration: String,
        apiClient: APIClient,
        accessToken: String?
    ) async {
        guard let accessToken else { return }
        do {
            _ = try await apiClient.mutePush(
                accessToken: accessToken,
                duration: duration,
                reason: "notification_action"
            )
        } catch {
            NSLog("POST /push/mute failed: \(error.localizedDescription)")
        }
    }

    /// NS-70 — sync intentional Pause end to backend (suppress remote morning push).
    static func syncPause(
        apiClient: APIClient,
        accessToken: String?,
        pauseUntil: Date
    ) async {
        guard let accessToken else { return }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        do {
            _ = try await apiClient.pausePush(
                accessToken: accessToken,
                pauseUntil: formatter.string(from: pauseUntil),
                reason: "profile_pause"
            )
        } catch {
            NSLog("POST /push/pause failed: \(error.localizedDescription)")
        }
    }

    /// NS-70 — clear Pause on early resume (does not cancel subscription).
    static func clearPause(
        apiClient: APIClient,
        accessToken: String?
    ) async {
        guard let accessToken else { return }
        do {
            _ = try await apiClient.resumePushPause(accessToken: accessToken)
        } catch {
            NSLog("POST /push/pause/resume failed: \(error.localizedDescription)")
        }
    }

    /// NS-100 — tell the server ritual is done for today's local day so remote
    /// morning dispatch skips at send time (do not trust enrollment snapshot alone).
    static func reportRitualDone(
        apiClient: APIClient,
        accessToken: String?,
        signal: String,
        dayKey: String = MorningPushSuppression.dayKey(),
        timezone: String = TimeZone.current.identifier
    ) async {
        guard let accessToken else { return }
        do {
            _ = try await apiClient.reportPushRitualDone(
                accessToken: accessToken,
                dayKey: dayKey,
                signal: signal,
                timezone: timezone
            )
        } catch {
            NSLog("POST /push/ritual-done failed: \(error.localizedDescription)")
        }
    }

    /// NS-114 — sync morning ignore cooldown so remote dispatch skips while resting.
    static func syncPushCooldown(
        apiClient: APIClient,
        accessToken: String?,
        cooldownActive: Bool,
        morningIgnoreStreak: Int,
        signal: String,
        dayKey: String = PushCooldownSettings.dayKey(),
        timezone: String = TimeZone.current.identifier
    ) async {
        guard let accessToken else { return }
        do {
            _ = try await apiClient.syncPushCooldown(
                accessToken: accessToken,
                cooldownActive: cooldownActive,
                morningIgnoreStreak: morningIgnoreStreak,
                dayKey: dayKey,
                signal: signal,
                timezone: timezone
            )
        } catch {
            NSLog("POST /push/cooldown failed: \(error.localizedDescription)")
        }
    }

    /// NS-153 — sync reactivation quiet so dormant outbound stays suppressed.
    static func syncReactivationQuiet(
        apiClient: APIClient,
        accessToken: String?,
        quietActive: Bool,
        ignoreStreak: Int,
        signal: String,
        touchId: String? = nil,
        timezone: String = TimeZone.current.identifier
    ) async {
        guard let accessToken else { return }
        do {
            _ = try await apiClient.syncReactivationQuiet(
                accessToken: accessToken,
                quietActive: quietActive,
                ignoreStreak: ignoreStreak,
                touchId: touchId,
                signal: signal,
                timezone: timezone
            )
        } catch {
            NSLog("POST /push/reactivation-quiet failed: \(error.localizedDescription)")
        }
    }
}

// MARK: - API payloads (NS-34 / NS-61)

struct DeviceRegistrationRequest: Encodable, Sendable {
    let apnsToken: String
    let timezone: String
    let environment: String
    let dailyPushEnabled: Bool

    enum CodingKeys: String, CodingKey {
        case apnsToken = "apns_token"
        case timezone
        case environment
        case dailyPushEnabled = "daily_push_enabled"
    }
}

struct DeviceRegistrationResponse: Decodable, Equatable, Sendable {
    let ok: Bool
    let dailyPushEnabled: Bool
    let timezone: String

    enum CodingKeys: String, CodingKey {
        case ok
        case dailyPushEnabled = "daily_push_enabled"
        case timezone
    }
}

struct PushPreferencesRequest: Encodable, Sendable {
    var dailyPushEnabled: Bool?
    var eveningWindDownEnabled: Bool?
    var quietHoursStart: String?
    var quietHoursEnd: String?
    /// Local morning ritual clock ``HH:MM`` (NS-87); default 08:00.
    var morningSendTime: String?
    var optOutReason: String?
    /// NS-156 — ISO-8601 UTC instant; remote morning sends wait until this.
    var firstGuidanceEligibleAt: String?

    enum CodingKeys: String, CodingKey {
        case dailyPushEnabled = "daily_push_enabled"
        case eveningWindDownEnabled = "evening_wind_down_enabled"
        case quietHoursStart = "quiet_hours_start"
        case quietHoursEnd = "quiet_hours_end"
        case morningSendTime = "morning_send_time"
        case optOutReason = "opt_out_reason"
        case firstGuidanceEligibleAt = "first_guidance_eligible_at"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(dailyPushEnabled, forKey: .dailyPushEnabled)
        try container.encodeIfPresent(eveningWindDownEnabled, forKey: .eveningWindDownEnabled)
        try container.encodeIfPresent(quietHoursStart, forKey: .quietHoursStart)
        try container.encodeIfPresent(quietHoursEnd, forKey: .quietHoursEnd)
        try container.encodeIfPresent(morningSendTime, forKey: .morningSendTime)
        try container.encodeIfPresent(optOutReason, forKey: .optOutReason)
        try container.encodeIfPresent(firstGuidanceEligibleAt, forKey: .firstGuidanceEligibleAt)
    }
}

struct PushPreferencesResponse: Decodable, Equatable, Sendable {
    let dailyPushEnabled: Bool
    let timezone: String?
    let hasDeviceToken: Bool
    let eveningWindDownEnabled: Bool?
    let quietHoursStart: String?
    let quietHoursEnd: String?
    let morningSendTime: String?
    let muteUntil: String?
    let pauseUntil: String?
    let optOutReason: String?

    enum CodingKeys: String, CodingKey {
        case dailyPushEnabled = "daily_push_enabled"
        case timezone
        case hasDeviceToken = "has_device_token"
        case eveningWindDownEnabled = "evening_wind_down_enabled"
        case quietHoursStart = "quiet_hours_start"
        case quietHoursEnd = "quiet_hours_end"
        case morningSendTime = "morning_send_time"
        case muteUntil = "mute_until"
        case pauseUntil = "pause_until"
        case optOutReason = "opt_out_reason"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        dailyPushEnabled = try c.decode(Bool.self, forKey: .dailyPushEnabled)
        timezone = try c.decodeIfPresent(String.self, forKey: .timezone)
        hasDeviceToken = try c.decodeIfPresent(Bool.self, forKey: .hasDeviceToken) ?? false
        eveningWindDownEnabled = try c.decodeIfPresent(Bool.self, forKey: .eveningWindDownEnabled)
        quietHoursStart = try c.decodeIfPresent(String.self, forKey: .quietHoursStart)
        quietHoursEnd = try c.decodeIfPresent(String.self, forKey: .quietHoursEnd)
        morningSendTime = try c.decodeIfPresent(String.self, forKey: .morningSendTime)
        muteUntil = try c.decodeIfPresent(String.self, forKey: .muteUntil)
        pauseUntil = try c.decodeIfPresent(String.self, forKey: .pauseUntil)
        optOutReason = try c.decodeIfPresent(String.self, forKey: .optOutReason)
    }
}

struct PausePushRequest: Encodable, Sendable {
    let pauseUntil: String
    let reason: String?

    enum CodingKeys: String, CodingKey {
        case pauseUntil = "pause_until"
        case reason
    }
}

struct PausePushResponse: Decodable, Equatable, Sendable {
    let pauseUntil: String?
    let dailyPushEnabled: Bool?

    enum CodingKeys: String, CodingKey {
        case pauseUntil = "pause_until"
        case dailyPushEnabled = "daily_push_enabled"
    }
}

struct MutePushRequest: Encodable, Sendable {
    let duration: String
    let reason: String?

    enum CodingKeys: String, CodingKey {
        case duration
        case reason
    }
}

struct MutePushResponse: Decodable, Equatable, Sendable {
    let muteUntil: String
    let duration: String
    let dailyPushEnabled: Bool?

    enum CodingKeys: String, CodingKey {
        case muteUntil = "mute_until"
        case duration
        case dailyPushEnabled = "daily_push_enabled"
    }
}

/// NS-100 — client reports ritual-done for remote morning eligibility.
struct RitualDoneRequest: Encodable, Sendable {
    let dayKey: String
    let signal: String
    let timezone: String

    enum CodingKeys: String, CodingKey {
        case dayKey = "day_key"
        case signal
        case timezone
    }
}

struct RitualDoneResponse: Decodable, Equatable, Sendable {
    let ritualDoneOn: String
    let signal: String

    enum CodingKeys: String, CodingKey {
        case ritualDoneOn = "ritual_done_on"
        case signal
    }
}

/// NS-114 — sync auto-cooldown after consecutive morning ignores.
struct CooldownSyncRequest: Encodable, Sendable {
    let cooldownActive: Bool
    let morningIgnoreStreak: Int
    let dayKey: String
    let signal: String
    let timezone: String

    enum CodingKeys: String, CodingKey {
        case cooldownActive = "cooldown_active"
        case morningIgnoreStreak = "morning_ignore_streak"
        case dayKey = "day_key"
        case signal
        case timezone
    }
}

struct CooldownSyncResponse: Decodable, Equatable, Sendable {
    let cooldownActive: Bool
    let morningIgnoreStreak: Int
    let dailyPushEnabled: Bool

    enum CodingKeys: String, CodingKey {
        case cooldownActive = "cooldown_active"
        case morningIgnoreStreak = "morning_ignore_streak"
        case dailyPushEnabled = "daily_push_enabled"
    }
}

/// NS-153 — sync reactivation quiet after ignored 節氣 / dormant touches.
struct ReactivationQuietSyncRequest: Encodable, Sendable {
    let quietActive: Bool
    let ignoreStreak: Int
    let touchId: String?
    let signal: String
    let timezone: String

    enum CodingKeys: String, CodingKey {
        case quietActive = "quiet_active"
        case ignoreStreak = "ignore_streak"
        case touchId = "touch_id"
        case signal
        case timezone
    }
}

struct ReactivationQuietSyncResponse: Decodable, Equatable, Sendable {
    let quietActive: Bool
    let ignoreStreak: Int
    let dailyPushEnabled: Bool

    enum CodingKeys: String, CodingKey {
        case quietActive = "quiet_active"
        case ignoreStreak = "ignore_streak"
        case dailyPushEnabled = "daily_push_enabled"
    }
}
