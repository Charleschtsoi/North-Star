import Foundation

/// Soft Sign in with Apple after first Daily value (NS-109).
///
/// Try-before-account: guest onboarding → wow → 每日 stays valid without Apple.
/// After 「今日已讀」 (NS-78), present a calm one-shot sheet. 「稍後」 persists
/// `appleSoftAskDeferred` and never auto-nags on a calendar timer. Intentional
/// re-ask lives on Profile 「使用 Apple 登入」 / Sync (NS-04 SignInView).
///
/// Stagger vs other soft surfaces (same session mutual exclusion):
/// NS-86 push soft-ask → **NS-109 auth** → NS-96 widget edu → NS-97 evening → NS-104 合盤.
enum AuthSoftAsk {
    /// Analytics event names (mirrored on `AnalyticsEvent`).
    enum AnalyticsName {
        static let shown = "auth_soft_ask_shown"
        static let accepted = "auth_soft_ask_accepted"
        static let deferred = "auth_soft_ask_deferred"
    }

    /// Persisted deferral after 「稍後」 — seals automatic soft path.
    static let deferredKey = "northstar.authSoftAsk.appleSoftAskDeferred"
    /// True after the automatic sheet was presented at least once.
    static let shownKey = "northstar.authSoftAsk.shown"
    /// Sealed after accept (signed in via soft path) — redundant with session but
    /// keeps offline tests independent of Keychain JWT.
    static let completedKey = "northstar.authSoftAsk.completed"

    /// Copy fragments banned on the soft-ask sheet (FOMO / paywall / fear).
    static let bannedCopyFragments: [String] = [
        "不登入會失去", "失去運勢", "錯過運勢", "必須登入", "否則無法",
        "升級", "訂閱", "Premium", "付費", "paywall",
        "開啟通知", "允許通知", "notification", "streak", "FOMO",
    ]

    // MARK: - Persistence

    static func isDeferred(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: deferredKey)
    }

    /// Alias matching the story AC name `appleSoftAskDeferred`.
    static var appleSoftAskDeferred: Bool { isDeferred() }

    static func hasShown(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: shownKey)
    }

    static func isCompleted(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: completedKey)
    }

    static func markDeferred(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: deferredKey)
    }

    static func markCompleted(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: completedKey)
    }

    // MARK: - Decision

    /// Whether the automatic soft sheet may present.
    ///
    /// Requires first Daily value (「今日已讀」), no valid Apple session, and
    /// no prior automatic show / deferral. Never uses a calendar nag timer.
    static func shouldShow(
        ritualComplete: Bool,
        isSignedIn: Bool,
        deferred: Bool,
        hasShown: Bool,
        isCompleted: Bool
    ) -> Bool {
        guard ritualComplete else { return false }
        guard !isSignedIn else { return false }
        guard !deferred else { return false }
        guard !hasShown else { return false }
        guard !isCompleted else { return false }
        return true
    }

    /// Evaluate using persisted keys + injected session flag (testable).
    static func evaluate(
        ritualComplete: Bool,
        isSignedIn: Bool,
        defaults: UserDefaults = .standard
    ) -> Bool {
        shouldShow(
            ritualComplete: ritualComplete,
            isSignedIn: isSignedIn,
            deferred: isDeferred(defaults: defaults),
            hasShown: hasShown(defaults: defaults),
            isCompleted: isCompleted(defaults: defaults)
        )
    }

    /// Record that the sheet was presented (one-shot automatic path).
    static func recordPresented(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: shownKey)
    }

    /// 「使用 Apple 登入」 succeeded — seal soft path.
    static func accept(defaults: UserDefaults = .standard) {
        markCompleted(defaults: defaults)
    }

    /// 「稍後」 — set `appleSoftAskDeferred`; never auto-reask.
    static func deferAsk(defaults: UserDefaults = .standard) {
        markDeferred(defaults: defaults)
    }
}

/// Bilingual copy bank for auth soft ask (繁中 primary / EN secondary).
enum AuthSoftAskCopy {
    static let headlineZh = "登入以同步與備份你的命盤"
    static let headlineEn = "Sign in to sync and back up your 命盤"
    static let bodyZh = "先體驗今日指引即可。準備好時，用 Apple 安全保存與同步你的排盤。"
    static let bodyEn = "Today’s guidance works as a guest. When you’re ready, Apple keeps your chart synced and backed up."
    static let primaryCTAZh = "使用 Apple 登入"
    static let primaryCTAEn = "Sign in with Apple"
    static let secondaryCTAZh = "稍後"
    static let secondaryCTAEn = "Later"

    struct Resolved {
        let headline: String
        let body: String
        let primaryCTA: String
        let secondaryCTA: String
        let privacy: String
    }

    static func resolve(language: AppPreferencesStore.Language) -> Resolved {
        switch language {
        case .en:
            return Resolved(
                headline: headlineEn,
                body: bodyEn,
                primaryCTA: primaryCTAEn,
                secondaryCTA: secondaryCTAEn,
                privacy: Brand.privacyPromiseZh
            )
        case .zhHant:
            return Resolved(
                headline: headlineZh,
                body: bodyZh,
                primaryCTA: primaryCTAZh,
                secondaryCTA: secondaryCTAZh,
                privacy: Brand.privacyPromiseZh
            )
        }
    }
}
