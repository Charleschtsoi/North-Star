import Foundation

/// Soft invite to enable NS-66 evening wind-down after 「今日已讀」 (NS-97).
///
/// Presents once (with at most one quiet retry ≥7 days after decline) when the
/// evening toggle is still OFF. Never mid-read; never fires OS notification
/// permission — Profile / NS-86 remain the durable controls.
enum EveningSoftEnable {
    /// Analytics event names (mirrored on `AnalyticsEvent`).
    enum AnalyticsName {
        static let shown = "evening_soft_enable_shown"
        static let accept = "evening_soft_enable_accept"
        static let decline = "evening_soft_enable_decline"
        static let coldOpen = "evening_cold_open"
    }

    /// Permanently done after accept, or after the one allowed retry is used.
    static let completedKey = "northstar.eveningSoftEnable.completed"
    static let shownOnceKey = "northstar.eveningSoftEnable.shownOnce"
    /// ISO8601 (or timeInterval) of first decline — gates the ≥7-day retry.
    static let declinedAtKey = "northstar.eveningSoftEnable.declinedAt"
    /// True after the single post-decline auto-retry has been consumed (shown).
    static let retryUsedKey = "northstar.eveningSoftEnable.retryUsed"

    /// Minimum quiet days before one auto-retry after decline.
    static let retryAfterDays = 7

    /// Inclusive start hour for evening cold-open land (civil clock; owner-tunable).
    static let eveningColdOpenStartHour = 19
    /// Exclusive end hour — window is `[start, end)`.
    static let eveningColdOpenEndHour = 22

    /// Copy fragments banned on the soft-enable sheet (sleep anxiety / guilt).
    static let bannedCopyFragments: [String] = [
        "失眠", "睡不好", "惡夢", "壞夜晚", "錯過", "再不", "必須",
        "大凶", "厄運", "streak", "連續", "斷簽",
        "nightmare", "can't sleep", "bad night", "guilt",
    ]

    // MARK: - Persistence

    static func isCompleted(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: completedKey)
    }

    static func markCompleted(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: completedKey)
    }

    static func hasShownOnce(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: shownOnceKey)
    }

    static func markShown(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: shownOnceKey)
    }

    static func declinedAt(defaults: UserDefaults = .standard) -> Date? {
        guard let raw = defaults.object(forKey: declinedAtKey) as? TimeInterval else {
            return nil
        }
        return Date(timeIntervalSince1970: raw)
    }

    static func markDeclined(
        at date: Date = .now,
        defaults: UserDefaults = .standard
    ) {
        defaults.set(date.timeIntervalSince1970, forKey: declinedAtKey)
    }

    static func hasUsedRetry(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: retryUsedKey)
    }

    static func markRetryUsed(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: retryUsedKey)
    }

    // MARK: - Decision

    /// Whether the soft-enable sheet may present.
    ///
    /// Requires ritual complete, evening still OFF, not permanently completed.
    /// First show: never shown before. Retry: declined ≥7 days ago and retry unused.
    static func shouldShow(
        ritualComplete: Bool,
        eveningEnabled: Bool,
        isCompleted: Bool,
        hasShownOnce: Bool,
        declinedAt: Date?,
        retryUsed: Bool,
        now: Date = .now,
        calendar: Calendar = .current,
        retryAfterDays: Int = retryAfterDays
    ) -> Bool {
        guard ritualComplete else { return false }
        guard !eveningEnabled else { return false }
        guard !isCompleted else { return false }

        if !hasShownOnce {
            // First invite after 「今日已讀」.
            return true
        }

        // At most one auto-retry ≥7 days after decline.
        guard let declinedAt, !retryUsed else { return false }
        guard let threshold = calendar.date(
            byAdding: .day,
            value: retryAfterDays,
            to: declinedAt
        ) else {
            return false
        }
        return now >= threshold
    }

    /// Evaluate using persisted keys + injected evening flag (testable).
    static func evaluate(
        ritualComplete: Bool,
        eveningEnabled: Bool = PushCadenceSettings.eveningWindDownEnabled,
        now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Bool {
        shouldShow(
            ritualComplete: ritualComplete,
            eveningEnabled: eveningEnabled,
            isCompleted: isCompleted(defaults: defaults),
            hasShownOnce: hasShownOnce(defaults: defaults),
            declinedAt: declinedAt(defaults: defaults),
            retryUsed: hasUsedRetry(defaults: defaults),
            now: now,
            calendar: calendar
        )
    }

    /// Record that the sheet was presented (first or retry).
    static func recordPresented(
        defaults: UserDefaults = .standard
    ) {
        let first = !hasShownOnce(defaults: defaults)
        markShown(defaults: defaults)
        if !first, declinedAt(defaults: defaults) != nil {
            markRetryUsed(defaults: defaults)
        }
    }

    /// Accept → enable NS-66 / NS-115 evening category; permanently complete soft-enable path.
    ///
    /// Does **not** request OS notification permission. Evening stays user-reversible.
    static func accept(
        eveningHour: Int = PushCadenceSettings.eveningHour,
        defaults: UserDefaults = .standard
    ) {
        let hour = EveningWindDownLibrary.allowedEveningHours.contains(eveningHour)
            ? eveningHour
            : EveningWindDownLibrary.defaultEveningHour
        PushCadenceSettings.eveningHour = hour
        PushCadenceSettings.eveningWindDownEnabled = true
        markCompleted(defaults: defaults)
    }

    /// Decline / dismiss — never guilt; schedule optional single retry ≥7 days.
    static func decline(
        at date: Date = .now,
        defaults: UserDefaults = .standard
    ) {
        markDeclined(at: date, defaults: defaults)
        // If this presentation already consumed the retry slot, seal completed.
        if hasUsedRetry(defaults: defaults) {
            markCompleted(defaults: defaults)
        }
    }

    // MARK: - Evening cold-open window

    /// Whether `date` falls inside the evening cold-open land window (default 19–21).
    static func isEveningColdOpenWindow(
        date: Date = .now,
        calendar: Calendar = .current,
        startHour: Int = eveningColdOpenStartHour,
        endHour: Int = eveningColdOpenEndHour
    ) -> Bool {
        let hour = calendar.component(.hour, from: date)
        return hour >= startHour && hour < endHour
    }
}

/// Bilingual copy bank for evening soft-enable (繁中 primary / EN secondary).
enum EveningSoftEnableCopy {
    static let headlineZh = "今晚想輕輕回顧嗎？"
    static let headlineEn = "Want a gentle evening check-in?"
    static let bodyZh = "開啟後，今晚可在每日輕輕收心——預設仍可關閉，不會多一則催促。"
    static let bodyEn = "Turn on a calm evening wind-down on Daily — stays optional, no extra nag."
    static let timeHintZh = "收心時段（安靜時段外）"
    static let timeHintEn = "Wind-down hour (outside quiet hours)"
    static let primaryCTAZh = "開啟今晚回顧"
    static let primaryCTAEn = "Enable tonight’s wind-down"
    static let secondaryCTAZh = "不用了"
    static let secondaryCTAEn = "No thanks"

    struct Resolved {
        let headline: String
        let body: String
        let timeHint: String
        let primaryCTA: String
        let secondaryCTA: String
    }

    static func resolve(language: AppPreferencesStore.Language) -> Resolved {
        switch language {
        case .en:
            return Resolved(
                headline: headlineEn,
                body: bodyEn,
                timeHint: timeHintEn,
                primaryCTA: primaryCTAEn,
                secondaryCTA: secondaryCTAEn
            )
        case .zhHant:
            return Resolved(
                headline: headlineZh,
                body: bodyZh,
                timeHint: timeHintZh,
                primaryCTA: primaryCTAZh,
                secondaryCTA: secondaryCTAZh
            )
        }
    }
}
