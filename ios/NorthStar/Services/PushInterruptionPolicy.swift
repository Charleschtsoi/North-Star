import Foundation
import UserNotifications

/// Apple interruption-level contract for 北辰 guidance pushes (NS-142).
///
/// Daily morning + evening guidance defaults to **passive** so Focus / Sleep /
/// Reduce Interruptions are respected. Time Sensitive and Critical are banned
/// for guidance — life guidance is leisure information, not a delivery or
/// medical emergency.
///
/// Remote APNs and local `UNMutableNotificationContent` share this mapper so
/// lock-screen urgency never diverges.
enum PushInterruptionPolicy {
    /// APNs / analytics string values (match Apple `interruption-level`).
    enum Level: String, CaseIterable, Sendable {
        case passive = "passive"
        case active = "active"
        case timeSensitive = "time-sensitive"
        case critical = "critical"

        /// Local UserNotifications mirror of the remote APNs level.
        var unInterruptionLevel: UNNotificationInterruptionLevel {
            switch self {
            case .passive: return .passive
            case .active: return .active
            case .timeSensitive: return .timeSensitive
            case .critical: return .critical
            }
        }
    }

    /// Categories owned by Daily / evening ritual guidance.
    static let guidanceCategories: Set<String> = [
        "daily_morning",
        "daily_evening",
        "morning",
        "evening",
        "guidance",
        "jin_yi_ju",
        PushCadenceSettings.categoryId,
        PushCadenceSettings.eveningCategoryId,
    ]

    /// Default for 「今日一句」 morning + evening wind-down.
    static let defaultGuidance: Level = .passive

    /// Levels that must never ship on guidance (Focus breakthrough banned).
    static let bannedForGuidance: Set<Level> = [.timeSensitive, .critical]

    /// Settings note (繁中) — next to notification prefs.
    static let settingsNoteZh = "北辰不會用緊急通知打斷你"
    /// Settings note (EN secondary).
    static let settingsNoteEn = "北辰 never uses urgent alerts to interrupt you"

    /// Resolve interruption level for a send category / slot.
    ///
    /// Morning + evening guidance → `.passive`. ``active`` is reserved for a
    /// future product decision and still never upgrades to Time Sensitive /
    /// Critical for guidance.
    static func level(
        category: String? = nil,
        slot: String? = nil
    ) -> Level {
        let keys = Set(
            [category, slot]
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .filter { !$0.isEmpty }
        )
        if keys.isEmpty || !keys.isDisjoint(with: guidanceCategories.map { $0.lowercased() }) {
            return defaultGuidance
        }
        return defaultGuidance
    }

    /// Coerce banned guidance levels to Passive and flag for analytics/ops.
    static func assertGuidanceSafe(_ level: Level) -> Level {
        if bannedForGuidance.contains(level) {
            return defaultGuidance
        }
        return level
    }

    /// Apply policy onto local notification content (matches remote APNs).
    static func apply(
        to content: UNMutableNotificationContent,
        category: String? = nil,
        slot: String? = nil
    ) -> Level {
        let resolved = assertGuidanceSafe(level(category: category, slot: slot))
        content.interruptionLevel = resolved.unInterruptionLevel
        // Mirror into userInfo so delivered analytics can read the dimension.
        var info = content.userInfo
        info["interruption_level"] = resolved.rawValue
        content.userInfo = info
        return resolved
    }
}
