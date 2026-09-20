import Foundation
import UIKit
import UserNotifications

/// APNs registration + backend sync for personalized morning push (NS-34).
///
/// Local `DailyReminderScheduler` still schedules an 08:00 local notification;
/// this service registers the device token with `PUT /push/device` so the
/// backend can also dispatch after the daily reading batch.
@MainActor
enum PushNotificationService {
    private static let tokenDefaultsKey = "northstar.push.apnsTokenHex"
    private static let environmentDefaultsKey = "northstar.push.apnsEnvironment"

    /// Hex-encoded APNs device token, if received from the system.
    static var apnsTokenHex: String? {
        get { UserDefaults.standard.string(forKey: tokenDefaultsKey) }
        set { UserDefaults.standard.set(newValue, forKey: tokenDefaultsKey) }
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
        // Soft-fail: local 08:00 reminder still works without APNs.
        NSLog("APNs registration failed: \(error.localizedDescription)")
    }

    /// Opt-in path used by onboarding + Profile — requests permission, registers
    /// for APNs, and upserts `/push/device` when a session token exists.
    static func enableRemotePush(
        apiClient: APIClient,
        accessToken: String?,
        timezone: String = TimeZone.current.identifier
    ) async {
        registerForRemoteNotifications()
        // NS-50 — push opt-in (Product Spec §9 opt-in rate).
        AnalyticsService.shared.trackPushOptIn(granted: true)
        await syncDeviceRegistration(
            apiClient: apiClient,
            accessToken: accessToken,
            dailyPushEnabled: true,
            timezone: timezone
        )
    }

    /// Profile toggle off — keep token, mark preference disabled on backend.
    static func disableRemotePush(
        apiClient: APIClient,
        accessToken: String?
    ) async {
        guard let accessToken, let token = apnsTokenHex, !token.isEmpty else { return }
        do {
            _ = try await apiClient.updatePushPreferences(
                accessToken: accessToken,
                dailyPushEnabled: false
            )
        } catch {
            // Best-effort: local disable already happened.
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
        let environment = UserDefaults.standard.string(forKey: environmentDefaultsKey) ?? "sandbox"
        let body = DeviceRegistrationRequest(
            apnsToken: apnsToken,
            timezone: timezone,
            environment: environment,
            dailyPushEnabled: dailyPushEnabled
        )
        do {
            _ = try await apiClient.registerPushDevice(body, accessToken: accessToken)
        } catch {
            NSLog("PUT /push/device failed: \(error.localizedDescription)")
        }
    }
}

// MARK: - API payloads (NS-34)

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
    let dailyPushEnabled: Bool

    enum CodingKeys: String, CodingKey {
        case dailyPushEnabled = "daily_push_enabled"
    }
}

struct PushPreferencesResponse: Decodable, Equatable, Sendable {
    let dailyPushEnabled: Bool
    let timezone: String?
    let hasDeviceToken: Bool

    enum CodingKeys: String, CodingKey {
        case dailyPushEnabled = "daily_push_enabled"
        case timezone
        case hasDeviceToken = "has_device_token"
    }
}
