import Foundation
import UserNotifications

/// NS-156 — post-Allow 「就這樣提醒你」 expectation confirm + first-send deferral.
///
/// After OS authorization becomes `.authorized`, show ≤1 calm confirmation sheet
/// per install and stamp ``firstGuidanceEligibleAt`` so the first guidance nudge
/// waits for the next ritual window (never an immediate welcome / catch-up blast).
enum PostAllowConfirm {
    static let shownKey = "northstar.postAllowConfirm.shown"
    static let firstGuidanceEligibleAtKey = "northstar.postAllowConfirm.firstGuidanceEligibleAt"

    /// Analytics companions (also mirrored on `AnalyticsEvent`).
    enum AnalyticsName {
        static let shown = "push_post_allow_confirm_shown"
        static let dismissed = "push_post_allow_confirm_dismissed"
        static let openPrefs = "push_post_allow_confirm_open_prefs"
        static let disableGuidance = "push_post_allow_confirm_disable_guidance"
    }

    /// Copy fragments banned on the post-Allow surface (fear / FOMO / upsell).
    static let bannedCopyFragments: [String] = [
        "錯過", "再不看", "連續", "斷簽", "破功", "streak",
        "升級", "訂閱", "Premium", "付費", "限時",
        "大吉", "大凶", "厄運", "災難", "命運",
    ]

    // MARK: - Idempotent confirm flag

    static func hasShown(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: shownKey)
    }

    /// Persist once-per-install flag (idempotent).
    static func markShown(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: shownKey)
    }

    /// Whether the post-Allow confirmation may present.
    ///
    /// Requires: OS ``authorized`` (not provisional / denied / notDetermined),
    /// and the once-per-install flag is still clear.
    static func shouldShow(
        osStatus: UNAuthorizationStatus,
        alreadyShown: Bool
    ) -> Bool {
        let kind = NotificationPermissionGateway.authKind(from: osStatus)
        guard kind == .authorized else { return false }
        guard !alreadyShown else { return false }
        return true
    }

    static func shouldShow(
        osStatus: UNAuthorizationStatus,
        defaults: UserDefaults = .standard
    ) -> Bool {
        shouldShow(osStatus: osStatus, alreadyShown: hasShown(defaults: defaults))
    }

    // MARK: - First guidance eligible-at

    /// Next ritual instant **after** `from` using the user's morning clock.
    ///
    /// If today's ritual clock is still strictly in the future, returns today;
    /// otherwise tomorrow (e.g. grant at 07:05 with ritual 07:00 → tomorrow).
    static func nextRitualInstant(
        after from: Date,
        hour: Int,
        minute: Int,
        timeZoneIANA: String? = nil
    ) -> Date {
        let iana = timeZoneIANA
            ?? UserLocalTime.storedIANA()
            ?? TimeZone.current.identifier
        let cal = UserLocalTime.calendar(iana: iana)
        var comps = cal.dateComponents([.year, .month, .day], from: from)
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        let todayFire = cal.date(from: comps) ?? from
        if todayFire > from { return todayFire }
        return cal.date(byAdding: .day, value: 1, to: todayFire)
            ?? todayFire.addingTimeInterval(86400)
    }

    /// Stamp eligible-at on first transition to authorized (idempotent).
    ///
    /// Uses the current ritual clock from ``PushCadenceSettings``. Does nothing
    /// if an eligible-at was already persisted for this install.
    @discardableResult
    static func stampFirstGuidanceEligibleAtIfNeeded(
        grantTime: Date = .now,
        defaults: UserDefaults = .standard,
        hour: Int? = nil,
        minute: Int? = nil
    ) -> Date {
        if let existing = firstGuidanceEligibleAt(defaults: defaults) {
            return existing
        }
        let fireHour = hour ?? PushCadenceSettings.morningSendHour
        let fireMinute = minute ?? PushCadenceSettings.morningSendMinute
        let eligible = nextRitualInstant(
            after: grantTime,
            hour: fireHour,
            minute: fireMinute
        )
        defaults.set(eligible.timeIntervalSince1970, forKey: firstGuidanceEligibleAtKey)
        return eligible
    }

    static func firstGuidanceEligibleAt(defaults: UserDefaults = .standard) -> Date? {
        let raw = defaults.double(forKey: firstGuidanceEligibleAtKey)
        guard raw > 0 else { return nil }
        return Date(timeIntervalSince1970: raw)
    }

    /// ISO-8601 UTC string for `/push` sync (nil when unset).
    static func firstGuidanceEligibleAtISO(defaults: UserDefaults = .standard) -> String? {
        guard let date = firstGuidanceEligibleAt(defaults: defaults) else { return nil }
        return ISO8601DateFormatter().string(from: date)
    }

    /// Advance a candidate fire so it is never before ``firstGuidanceEligibleAt``.
    static func clampFireDate(
        _ candidate: Date,
        defaults: UserDefaults = .standard,
        hour: Int? = nil,
        minute: Int? = nil
    ) -> Date {
        guard let eligible = firstGuidanceEligibleAt(defaults: defaults) else {
            return candidate
        }
        if candidate >= eligible { return candidate }
        let fireHour = hour ?? PushCadenceSettings.morningSendHour
        let fireMinute = minute ?? PushCadenceSettings.morningSendMinute
        // Jump to the next ritual day-key at/after eligible.
        return nextRitualInstant(
            after: eligible.addingTimeInterval(-1),
            hour: fireHour,
            minute: fireMinute
        )
    }

    /// Clear for tests only.
    static func resetForTests(defaults: UserDefaults) {
        defaults.removeObject(forKey: shownKey)
        defaults.removeObject(forKey: firstGuidanceEligibleAtKey)
    }
}

/// Bilingual post-Allow confirm copy (繁中 primary / EN secondary).
enum PostAllowConfirmCopy {
    static let titleZh = "就這樣提醒你"
    static let titleEn = "We'll remind you like this"
    static let benefitZh = "晨間今日指引"
    static let benefitEn = "Morning daily guidance"

    static let primaryCTAZh = "知道了"
    static let primaryCTAEn = "Got it"
    static let secondaryCTAZh = "調整提醒"
    static let secondaryCTAEn = "Adjust reminders"
    static let tertiaryCTAZh = "先不要"
    static let tertiaryCTAEn = "Not now"

    struct Resolved {
        let title: String
        let body: String
        let primaryCTA: String
        let secondaryCTA: String
        let tertiaryCTA: String
        let primaryCTAA11yEn: String
        let secondaryCTAA11yEn: String
        let tertiaryCTAA11yEn: String
    }

    /// Body names the benefit + send window (ritual time or default quiet-safe morning).
    static func resolve(
        language: AppPreferencesStore.Language,
        windowLabelZh: String
    ) -> Resolved {
        let windowEn = windowLabelZh // HH:mm labels are shared
        switch language {
        case .en:
            return Resolved(
                title: titleEn,
                body: "You'll get \(benefitEn) around \(windowEn). Change this anytime in Profile → Notifications.",
                primaryCTA: primaryCTAEn,
                secondaryCTA: secondaryCTAEn,
                tertiaryCTA: tertiaryCTAEn,
                primaryCTAA11yEn: primaryCTAEn,
                secondaryCTAA11yEn: secondaryCTAEn,
                tertiaryCTAA11yEn: tertiaryCTAEn
            )
        case .zhHant:
            return Resolved(
                title: titleZh,
                body: "之後會在 \(windowLabelZh) 用一句「\(benefitZh)」輕輕提醒你。想改時間或關閉，可到「我的 → 通知」。",
                primaryCTA: primaryCTAZh,
                secondaryCTA: secondaryCTAZh,
                tertiaryCTA: tertiaryCTAZh,
                primaryCTAA11yEn: primaryCTAEn,
                secondaryCTAA11yEn: secondaryCTAEn,
                tertiaryCTAA11yEn: tertiaryCTAEn
            )
        }
    }

    /// Assert resolved copy never includes banned fragments (test helper).
    static func containsBannedFragment(_ text: String) -> Bool {
        PostAllowConfirm.bannedCopyFragments.contains { text.localizedCaseInsensitiveContains($0) }
    }
}
