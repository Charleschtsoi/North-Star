import Foundation

/// NS-77 — cold/warm open daypart landing: morning icon opens land on 每日.
///
/// Morning window defaults to local 05:00–11:59 (aligned with
/// ``IdentityGreetingDaypart`` morning + NS-61 quiet-hours end). Outside that
/// window we never forcibly override the last-selected tab. Deep links /
/// notification / widget destinations always win.
@MainActor
enum ColdOpenDaypartPolicy {
    /// Inclusive start hour for the morning land window (civil clock).
    static let morningStartHour = 5
    /// Exclusive end hour — window is `[morningStartHour, morningEndHour)`.
    static let morningEndHour = 12

    /// UserDefaults key for 「早晨開啟時先看每日」 (default ON).
    static let preferDailyKey = "northstar.prefs.morningOpenDaily"

    /// Analytics event name (NS-50 companion; outside core funnel).
    static let analyticsEventName = "cold_open_landed_daily"

    /// Profile / settings copy — 繁中 primary.
    static let settingTitleZh = "早晨開啟時先看每日"
    static let settingTitleEn = "Open on Daily in the morning"
    static let settingDetailZh = "預設開啟 · 早上從圖示進入時先到今日指引；關閉後保留上次分頁"
    static let settingDetailEn = "Default on · morning icon opens land on today’s guidance; off keeps last tab"

    // MARK: - Preference

    /// 「早晨開啟時先看每日」 — default `true` when unset.
    static var preferDailyOnMorningOpen: Bool {
        get {
            let defaults = UserDefaults.standard
            if defaults.object(forKey: preferDailyKey) == nil {
                return true
            }
            return defaults.bool(forKey: preferDailyKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: preferDailyKey)
        }
    }

    /// Testable preference read against an injected store.
    static func preferDailyOnMorningOpen(defaults: UserDefaults) -> Bool {
        if defaults.object(forKey: preferDailyKey) == nil {
            return true
        }
        return defaults.bool(forKey: preferDailyKey)
    }

    static func setPreferDailyOnMorningOpen(_ value: Bool, defaults: UserDefaults) {
        defaults.set(value, forKey: preferDailyKey)
    }

    // MARK: - Daypart window

    /// Whether `date` falls inside the morning land window (default 05–11 local).
    static func isMorningWindow(
        date: Date = Date(),
        calendar: Calendar = .current,
        startHour: Int = morningStartHour,
        endHour: Int = morningEndHour
    ) -> Bool {
        let hour = calendar.component(.hour, from: date)
        return hour >= startHour && hour < endHour
    }

    /// Daypart string for analytics — reuses NS-63 buckets.
    static func daypartName(
        date: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        IdentityGreetingDaypart.resolve(date: date, calendar: calendar).rawValue
    }

    // MARK: - Landing decision

    /// Resolve whether this activation should force the Daily tab.
    ///
    /// - Returns: `.daily` when morning + preference ON + no external destination;
    ///   `nil` when the last-selected tab should be kept.
    static func landingTab(
        date: Date = Date(),
        calendar: Calendar = .current,
        preferDaily: Bool? = nil,
        hasExternalDestination: Bool
    ) -> AppTab? {
        // Notification / widget / universal-link destinations always win.
        if hasExternalDestination {
            return nil
        }
        let prefer = preferDaily ?? preferDailyOnMorningOpen
        guard prefer else { return nil }
        guard isMorningWindow(date: date, calendar: calendar) else {
            return nil
        }
        return .daily
    }

    /// Apply morning land onto `navigation` when eligible.
    ///
    /// - Returns: `true` when Daily was selected by this policy (analytics should fire).
    @discardableResult
    static func applyIfNeeded(
        to navigation: AppNavigationStore,
        date: Date = Date(),
        calendar: Calendar = .current,
        preferDaily: Bool? = nil
    ) -> Bool {
        let external = navigation.consumeExternalDestinationSuppression()
        guard let tab = landingTab(
            date: date,
            calendar: calendar,
            preferDaily: preferDaily,
            hasExternalDestination: external
        ) else {
            return false
        }
        navigation.selectedTab = tab
        return tab == .daily
    }
}
