import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Soft, one-time Home / Lock Screen widget install education (NS-96).
///
/// Prefer presenting after first 「今日已讀」 (NS-78). Never cold-launch before
/// Daily value, never while Pause (NS-70) is active, and never when WidgetKit
/// already reports an active 北辰 configuration.
enum WidgetInstallEducation {
    /// Analytics event names (mirrored on `AnalyticsEvent`).
    enum AnalyticsName {
        static let shown = "widget_edu_shown"
        static let dismiss = "widget_edu_dismiss"
        static let done = "widget_edu_done"
        /// Optional later — fire when `getCurrentConfigurations` detects install.
        static let installed = "widget_installed"
    }

    static let completedKey = "northstar.widgetEdu.completed"
    static let shownOnceKey = "northstar.widgetEdu.shownOnce"
    /// Dedupes optional `widget_installed` analytics (fire at most once).
    static let installedTrackedKey = "northstar.widgetEdu.installedTracked"

    /// Copy fragments banned on the education sheet (FOMO / streak / fear).
    static let bannedCopyFragments: [String] = [
        "錯過", "再不看", "忘記", "忘了", "連續", "斷簽", "破功", "streak",
        "升級", "訂閱", "Premium", "付費", "限時",
        "大吉", "大凶", "厄運", "災難", "badge",
        "Live Activity", "Dynamic Island",
    ]

    // MARK: - Persistence

    /// True after primary 「我知道了」 or secondary 「稍後」 — sheet never reappears.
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

    static func hasTrackedInstall(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: installedTrackedKey)
    }

    /// Returns `true` the first time an active widget is recorded for analytics.
    @discardableResult
    static func markInstalledTracked(defaults: UserDefaults = .standard) -> Bool {
        guard !hasTrackedInstall(defaults: defaults) else { return false }
        defaults.set(true, forKey: installedTrackedKey)
        return true
    }

    // MARK: - Decision

    /// Whether the soft education sheet may present.
    ///
    /// Requires: Daily value done (prefer ritual complete), not yet completed,
    /// not paused, and no active NorthStar widget configuration.
    static func shouldShow(
        dailyValueDone: Bool,
        isPaused: Bool,
        hasActiveWidget: Bool,
        isCompleted: Bool
    ) -> Bool {
        guard dailyValueDone else { return false }
        guard !isCompleted else { return false }
        guard !isPaused else { return false }
        guard !hasActiveWidget else { return false }
        return true
    }

    /// Evaluate using persisted keys + injected widget / pause flags (testable).
    static func evaluate(
        ritualComplete: Bool,
        isPaused: Bool = GuidancePauseSettings.isPaused,
        hasActiveWidget: Bool,
        defaults: UserDefaults = .standard
    ) -> Bool {
        shouldShow(
            dailyValueDone: ritualComplete,
            isPaused: isPaused,
            hasActiveWidget: hasActiveWidget,
            isCompleted: isCompleted(defaults: defaults)
        )
    }

    // MARK: - WidgetKit probe

    /// Query WidgetKit for an active Daily guidance configuration (NS-62 kind).
    ///
    /// When WidgetKit is unavailable (unit-test host / Linux), returns `false`
    /// so callers can still exercise the education path with an injected flag.
    static func fetchHasActiveWidget(
        kind: String = DailyGuidanceWidgetKind.id
    ) async -> Bool {
#if canImport(WidgetKit)
        await withCheckedContinuation { continuation in
            WidgetCenter.shared.getCurrentConfigurations { result in
                switch result {
                case .success(let configs):
                    let active = configs.contains { $0.kind == kind }
                    continuation.resume(returning: active)
                case .failure:
                    continuation.resume(returning: false)
                }
            }
        }
#else
        false
#endif
    }
}

/// Bilingual copy bank for widget install education (繁中 primary / EN secondary).
enum WidgetInstallEducationCopy {
    static let headlineZh = "把今日指引放在桌面"
    static let headlineEn = "Keep today’s guidance on your Home Screen"
    static let teaserZh = "小組件只顯示身份一行與今日首句——不是完整每日內容。"
    static let teaserEn = "The widget shows only your identity line and today’s first sentence — never the full Daily card."
    static let step1Zh = "長按主畫面空白處 → 左上角「＋」→ 搜尋「北辰」"
    static let step1En = "Long-press Home → tap + → search 北辰"
    static let step2Zh = "可選主畫面或鎖定畫面，擇一即可"
    static let step2En = "Home Screen or Lock Screen — either is enough"
    static let primaryCTAZh = "我知道了"
    static let primaryCTAEn = "Got it"
    static let secondaryCTAZh = "稍後"
    static let secondaryCTAEn = "Later"

    struct Resolved {
        let headline: String
        let teaser: String
        let step1: String
        let step2: String
        let primaryCTA: String
        let secondaryCTA: String
    }

    static func resolve(language: AppPreferencesStore.Language) -> Resolved {
        switch language {
        case .en:
            return Resolved(
                headline: headlineEn,
                teaser: teaserEn,
                step1: step1En,
                step2: step2En,
                primaryCTA: primaryCTAEn,
                secondaryCTA: secondaryCTAEn
            )
        case .zhHant:
            return Resolved(
                headline: headlineZh,
                teaser: teaserZh,
                step1: step1Zh,
                step2: step2Zh,
                primaryCTA: primaryCTAZh,
                secondaryCTA: secondaryCTAZh
            )
        }
    }
}
