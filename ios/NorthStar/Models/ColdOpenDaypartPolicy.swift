import Foundation

/// NS-77 / NS-97 — cold/warm open daypart landing on 每日.
///
/// Morning window defaults to local 05:00–11:59 (aligned with
/// ``IdentityGreetingDaypart`` morning + NS-61 quiet-hours end). Evening
/// window (NS-97, default 19:00–21:59) lands on Daily when NS-66 wind-down is
/// opted in, so the wind-down card is discoverable. Deep links / notification /
/// widget destinations always win.
@MainActor
enum ColdOpenDaypartPolicy {
    /// Inclusive start hour for the morning land window (civil clock).
    static let morningStartHour = 5
    /// Exclusive end hour — window is `[morningStartHour, morningEndHour)`.
    static let morningEndHour = 12

    /// Inclusive start hour for evening wind-down land (NS-97; owner-tunable).
    static let eveningStartHour = EveningSoftEnable.eveningColdOpenStartHour
    /// Exclusive end hour — window is `[eveningStartHour, eveningEndHour)`.
    static let eveningEndHour = EveningSoftEnable.eveningColdOpenEndHour

    /// UserDefaults key for 「早晨開啟時先看每日」 (default ON).
    static let preferDailyKey = "northstar.prefs.morningOpenDaily"

    /// Analytics event name (NS-50 companion; outside core funnel).
    static let analyticsEventName = "cold_open_landed_daily"
    /// NS-97 evening cold-open analytics (outside core funnel).
    static let eveningAnalyticsEventName = EveningSoftEnable.AnalyticsName.coldOpen

    /// Why Daily was selected on cold/warm open.
    enum LandingKind: String, Equatable, Sendable {
        case morning
        case evening
    }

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

    /// Whether `date` falls inside the evening wind-down land window (default 19–21).
    static func isEveningWindow(
        date: Date = Date(),
        calendar: Calendar = .current,
        startHour: Int = eveningStartHour,
        endHour: Int = eveningEndHour
    ) -> Bool {
        EveningSoftEnable.isEveningColdOpenWindow(
            date: date,
            calendar: calendar,
            startHour: startHour,
            endHour: endHour
        )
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
    /// Morning (NS-77) wins first when preference ON. Evening (NS-97) lands when
    /// NS-66 wind-down is enabled and the clock is in the evening window.
    /// Notification / widget / universal-link destinations always win.
    ///
    /// - Returns: `.daily` with a ``LandingKind`` when policy selects Daily;
    ///   `nil` when the last-selected tab should be kept.
    static func landingTab(
        date: Date = Date(),
        calendar: Calendar = .current,
        preferDaily: Bool? = nil,
        eveningEnabled: Bool = PushCadenceSettings.eveningWindDownEnabled,
        hasExternalDestination: Bool
    ) -> (AppTab, LandingKind)? {
        // Notification / widget / universal-link destinations always win.
        if hasExternalDestination {
            return nil
        }
        let prefer = preferDaily ?? preferDailyOnMorningOpen
        if prefer, isMorningWindow(date: date, calendar: calendar) {
            return (.daily, .morning)
        }
        // NS-97 — evening wind-down discoverability (opt-in only).
        if eveningEnabled, isEveningWindow(date: date, calendar: calendar) {
            return (.daily, .evening)
        }
        return nil
    }

    /// Apply morning / evening land onto `navigation` when eligible.
    ///
    /// - Returns: `true` when Daily was selected by this policy (legacy Bool API).
    @discardableResult
    static func applyIfNeeded(
        to navigation: AppNavigationStore,
        date: Date = Date(),
        calendar: Calendar = .current,
        preferDaily: Bool? = nil,
        eveningEnabled: Bool = PushCadenceSettings.eveningWindDownEnabled
    ) -> Bool {
        applyDetailed(
            to: navigation,
            date: date,
            calendar: calendar,
            preferDaily: preferDaily,
            eveningEnabled: eveningEnabled
        ) != nil
    }

    /// Apply daypart land and return which branch selected Daily (for analytics).
    @discardableResult
    static func applyDetailed(
        to navigation: AppNavigationStore,
        date: Date = Date(),
        calendar: Calendar = .current,
        preferDaily: Bool? = nil,
        eveningEnabled: Bool = PushCadenceSettings.eveningWindDownEnabled
    ) -> LandingKind? {
        let external = navigation.consumeExternalDestinationSuppression()
        guard let (tab, kind) = landingTab(
            date: date,
            calendar: calendar,
            preferDaily: preferDaily,
            eveningEnabled: eveningEnabled,
            hasExternalDestination: external
        ) else {
            return nil
        }
        navigation.selectedTab = tab
        return kind
    }
}
