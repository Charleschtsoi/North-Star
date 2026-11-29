import Foundation

/// Intentional Pause ritual for daily guidance (NS-70).
///
/// Finite agency mute: suppress morning remote push + evening wind-down locals
/// without cancelling subscription or deleting chart data. Distinct from NS-61
/// short mute (24h / 7d notification actions).
enum GuidancePauseSettings {
    private enum Keys {
        static let pauseUntil = "northstar.pause.pauseUntil"
        static let pendingWelcome = "northstar.pause.pendingWelcomeAfterPause"
        /// Last calm identity line retained for the widget while paused.
        static let lastIdentity = "northstar.pause.lastIdentityLine"
    }

    /// Preset finite durations (acceptance defaults).
    static let presetDays: [Int] = [3, 7, 14]

    /// Ethical ban fragments — FOMO / shame while pausing (NS-70 / NS-51).
    static let bannedGuiltFragments: [String] = [
        "錯過命運",
        "we miss you",
        "come back or else",
        "streak broken",
        "斷簽",
        "破功",
        "暫停會錯過",
        "再不回來",
    ]

    // MARK: - Persistence

    /// Local end of Pause; `nil` means not paused.
    static var pauseUntil: Date? {
        get {
            let interval = UserDefaults.standard.double(forKey: Keys.pauseUntil)
            guard interval > 0 else { return nil }
            return Date(timeIntervalSince1970: interval)
        }
        set {
            if let newValue {
                UserDefaults.standard.set(newValue.timeIntervalSince1970, forKey: Keys.pauseUntil)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.pauseUntil)
            }
        }
    }

    /// One-shot flag: next cold/warm open should show NS-124 「暫停結束」 resume.
    ///
    /// Notion / product name: `show_pause_resume`. Supersedes NS-65 / NS-71
    /// gap sheets for that open (see ``ReentryPolicy``).
    static var pendingWelcomeAfterPause: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.pendingWelcome) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.pendingWelcome) }
    }

    /// Alias for ``pendingWelcomeAfterPause`` (`show_pause_resume` in NS-124).
    static var showPauseResume: Bool {
        get { pendingWelcomeAfterPause }
        set { pendingWelcomeAfterPause = newValue }
    }

    /// Calm identity line for the widget while paused (never guilt countdown).
    static var lastIdentityLine: String? {
        get { UserDefaults.standard.string(forKey: Keys.lastIdentity) }
        set {
            if let newValue, !newValue.isEmpty {
                UserDefaults.standard.set(newValue, forKey: Keys.lastIdentity)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.lastIdentity)
            }
        }
    }

    /// True when an active Pause window is still in the future.
    static var isPaused: Bool {
        guard let until = pauseUntil else { return false }
        return until > Date()
    }

    // MARK: - Start / resume

    /// Begin Pause for a preset number of whole local days (end of last day ~23:59:59).
    @discardableResult
    static func startPause(
        days: Int,
        from now: Date = .now,
        calendar: Calendar = .current,
        identityLine: String? = nil
    ) -> Date {
        let clamped = presetDays.contains(days) ? days : (presetDays.first ?? 3)
        let startOfToday = calendar.startOfDay(for: now)
        guard let endDay = calendar.date(byAdding: .day, value: clamped, to: startOfToday) else {
            let fallback = now.addingTimeInterval(TimeInterval(clamped * 86_400))
            pauseUntil = fallback
            if let identityLine { lastIdentityLine = identityLine }
            return fallback
        }
        // Exclusive end at local midnight of day+N (pause through day N inclusive).
        pauseUntil = endDay
        pendingWelcomeAfterPause = false
        if let identityLine { lastIdentityLine = identityLine }
        return endDay
    }

    /// Begin Pause until a custom end date (acceptance: 自訂結束日).
    ///
    /// End is normalized to start-of-day of the chosen calendar day (exclusive end
    /// semantics: paused while `now < pauseUntil`).
    @discardableResult
    static func startPause(
        until endDate: Date,
        calendar: Calendar = .current,
        identityLine: String? = nil
    ) -> Date {
        let end = calendar.startOfDay(for: endDate)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now))
            ?? .now.addingTimeInterval(86_400)
        let resolved = max(end, tomorrow)
        pauseUntil = resolved
        pendingWelcomeAfterPause = false
        if let identityLine { lastIdentityLine = identityLine }
        return resolved
    }

    /// Early resume — clears Pause and queues NS-124 「暫停結束」 for next open.
    static func resumeEarly() {
        guard isPaused || pauseUntil != nil else { return }
        pauseUntil = nil
        showPauseResume = true
    }

    /// Auto-expire when the window has elapsed; queues Pause-resume once.
    ///
    /// Call on foreground / appear. Returns `true` when an expiry was consumed.
    @discardableResult
    static func consumeAutoExpiryIfNeeded(now: Date = .now) -> Bool {
        guard let until = pauseUntil, until <= now else { return false }
        pauseUntil = nil
        showPauseResume = true
        return true
    }

    /// Consume the one-shot post-Pause resume flag (`show_pause_resume`).
    @discardableResult
    static func consumePendingWelcome() -> Bool {
        guard showPauseResume else { return false }
        showPauseResume = false
        return true
    }

    // MARK: - Copy / status

    /// Status line 「暫停至 {date}」 (繁中 primary).
    static func statusLabelZh(
        dateFormatter: DateFormatter? = nil,
        calendar: Calendar = .current
    ) -> String? {
        guard let until = pauseUntil, until > Date() else { return nil }
        let formatter = dateFormatter ?? Self.defaultDateFormatter(calendar: calendar)
        return "暫停至 \(formatter.string(from: until))"
    }

    static func defaultDateFormatter(calendar: Calendar = .current) -> DateFormatter {
        let f = DateFormatter()
        f.calendar = calendar
        f.locale = Locale(identifier: "zh_Hant_TW")
        f.timeZone = calendar.timeZone
        f.dateFormat = "M月d日"
        return f
    }

    /// Calm widget one-liner while paused — never guilt / bad-luck countdown.
    static var pausedWidgetOneLinerZh: String { "暫停中 · 需要時再回來" }
    static var pausedWidgetOneLinerEn: String { "Paused — return when you are ready" }

    static func containsBannedGuilt(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return bannedGuiltFragments.contains { fragment in
            text.contains(fragment) || lowered.contains(fragment.lowercased())
        }
    }

    // MARK: - Localization chrome

    enum KeysL10n {
        static let title = "guidance_pause.title"
        static let subtitle = "guidance_pause.subtitle"
        static let earlyResume = "guidance_pause.early_resume"
        static let customEnd = "guidance_pause.custom_end"
        static let days3 = "guidance_pause.days_3"
        static let days7 = "guidance_pause.days_7"
        static let days14 = "guidance_pause.days_14"
    }

    private static let zhHant: [String: String] = [
        KeysL10n.title: "暫停每日指引",
        KeysL10n.subtitle: "需要安靜幾天？可以暫停。回來時不會有斷簽。",
        KeysL10n.earlyResume: "提早恢復",
        KeysL10n.customEnd: "自訂結束日",
        KeysL10n.days3: "3 天",
        KeysL10n.days7: "7 天",
        KeysL10n.days14: "14 天",
    ]

    private static let en: [String: String] = [
        KeysL10n.title: "Pause daily guidance",
        KeysL10n.subtitle: "Need a quieter stretch? Pause — no broken streak when you return.",
        KeysL10n.earlyResume: "Resume early",
        KeysL10n.customEnd: "Custom end date",
        KeysL10n.days3: "3 days",
        KeysL10n.days7: "7 days",
        KeysL10n.days14: "14 days",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }
}
