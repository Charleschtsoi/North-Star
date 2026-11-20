import Foundation
import UserNotifications

/// Purpose-driven push preference categories (NS-115).
///
/// Master OS permission stays shared. Each category is an independent toggle
/// with benefit copy so users can keep 「晨間指引」 without all-or-nothing
/// disable when evening (or other) isn't for them.
enum NotificationCategory: String, CaseIterable, Sendable {
    /// Morning 「今日一句」 at the ritual clock (MVP required; soft-ask promise).
    case morningDaily = "morning"
    /// Optional evening wind-down (default OFF; NS-97 soft-enable path).
    case eveningWindDown = "evening"

    /// Analytics property value for `push_category_toggled`.
    var analyticsKey: String { rawValue }

    /// 繁中 row title.
    var titleZh: String {
        switch self {
        case .morningDaily: return "晨間指引"
        case .eveningWindDown: return "晚間收束"
        }
    }

    /// EN secondary row title.
    var titleEn: String {
        switch self {
        case .morningDaily: return "Morning guidance"
        case .eveningWindDown: return "Evening wind-down"
        }
    }

    /// Benefit one-liner (繁中 primary) — Headspace-style purpose copy.
    var benefitZh: String {
        switch self {
        case .morningDaily:
            return "每天一句今日指引，選你有空的早晨片刻"
        case .eveningWindDown:
            return "可選的今晚收束——不會打擾你的睡眠時段"
        }
    }

    /// Benefit one-liner (EN secondary).
    var benefitEn: String {
        switch self {
        case .morningDaily:
            return "One calm daily line — pick a morning moment you have"
        case .eveningWindDown:
            return "Optional evening close — never during sleep hours"
        }
    }

    /// MVP ships only these two — never marketing / promo / 「升級」.
    static let mvpCategories: [NotificationCategory] = [.morningDaily, .eveningWindDown]

    /// Banned FOMO chrome on prefs (no unread red-dot on Settings).
    static let bannedPrefsChromeFragments: [String] = [
        "升級", "未讀", "紅點", "promo", "marketing", "upsell", "FOMO", "badge",
    ]

    // MARK: - Enable flags (UserDefaults via existing keys)

    /// Morning maps to ``DailyReminderScheduler.isEnabled`` (NS-34 / NS-61).
    /// Evening maps to ``PushCadenceSettings.eveningWindDownEnabled`` (NS-66 / NS-97).
    var isEnabled: Bool {
        get {
            switch self {
            case .morningDaily:
                return DailyReminderScheduler.isEnabled
            case .eveningWindDown:
                return PushCadenceSettings.eveningWindDownEnabled
            }
        }
        set {
            switch self {
            case .morningDaily:
                DailyReminderScheduler.isEnabled = newValue
            case .eveningWindDown:
                PushCadenceSettings.eveningWindDownEnabled = newValue
            }
        }
    }

    /// Default ON for morning (when user opts in); evening defaults OFF.
    static var morningDefaultEnabled: Bool { true }
    static var eveningDefaultEnabled: Bool { false }

    /// Pending local notification IDs owned by this category.
    var pendingIdentifiers: [String] {
        switch self {
        case .morningDaily:
            return [DailyReminderScheduler.notificationID]
        case .eveningWindDown:
            return [DailyReminderScheduler.eveningNotificationID]
        }
    }

    /// Cancel this category's pending locals only — never revokes OS permission
    /// or the other category's pending requests.
    func cancelPendingLocals() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: pendingIdentifiers)
    }

    func title(language: AppPreferencesStore.Language) -> String {
        language == .en ? titleEn : titleZh
    }

    func benefit(language: AppPreferencesStore.Language) -> String {
        language == .en ? benefitEn : benefitZh
    }
}

/// Soft-ask (NS-86) must promise the morning category only — never bundle evening.
enum NotificationCategorySoftAskPromise {
    static let morningOnlyZh = "僅開啟「晨間指引」· 晚間收束可之後再選"
    static let morningOnlyEn = "Enables Morning guidance only — evening stays optional"
    /// Fragments that must never appear in soft-ask as a required Allow bundle.
    static let bannedEveningBundleFragments: [String] = [
        "晚間必開", "含晚間", "同時開啟晚間", "evening required", "must enable evening",
    ]
}
