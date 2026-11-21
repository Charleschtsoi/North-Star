import Foundation

/// NS-116 — when a soft paywall / StoreKit sheet may interrupt 每日.
///
/// Protects the free morning ritual (「今日一句」 → skim → optional depth → 「今日已讀」)
/// from mid-read money chrome. Soft asks are allowed only after ritual complete
/// or when the user taps an explicitly Premium-labeled depth control.
enum DailyRitualPaywallPolicy {
    /// Analytics event names (mirrored on `AnalyticsEvent`).
    enum AnalyticsName {
        static let blockedMidRitual = "daily_paywall_blocked_mid_ritual"
        static let softUpsellAfterComplete = "daily_soft_upsell_after_complete"
        static let softUpsellDismiss = "daily_soft_upsell_dismiss"
    }

    /// Ritual phase consulted before any paywall presenter.
    enum Phase: String, Sendable, Equatable {
        /// Cold open / payload loading — lead not yet readable.
        case loading
        /// 「今日一句」 / dual peek visible; user still skimming.
        case leadVisible
        /// Expanding depth (何以如此 / scores / 宜忌) before 「今日已讀」.
        case expanding
        /// Lead + depth readable but ritual not yet marked done.
        case beforeComplete
        /// User tapped 「今日已讀」 for the local day.
        case afterComplete
    }

    /// Why a presenter wants to show SoftPaywall / soft upsell.
    enum Intent: String, Sendable, Equatable {
        /// Auto modal on cold open / morning land.
        case autoColdOpen
        /// Auto modal mid-scroll of lead / dual peek / scores / 宜忌.
        case autoMidScroll
        /// Timed pop after N seconds of reading.
        case timedPop
        /// Optional soft ask after 「今日已讀」.
        case afterCompleteSoftAsk
        /// User tapped a Premium-labeled depth control.
        case userTappedPremiumDepth
    }

    /// Outcome of a paywall presentation request.
    enum Decision: Equatable, Sendable {
        case allow
        case block(reason: String)
    }

    /// Persisted dismiss for the optional post-complete soft upsell (local day).
    static let softUpsellDismissedDayKey = "northstar.dailyRitual.softUpsellDismissedDay"
    static let softUpsellShownDayKey = "northstar.dailyRitual.softUpsellShownDay"

    /// Copy fragments banned on Daily soft-upsell / lead chrome (NS-116 / NS-51).
    static let bannedCopyFragments: [String] = [
        "今日運勢將過期",
        "運勢將過期",
        "unlock before",
        "luck fades",
        "大吉大利",
        "保證發財",
        "保證治病",
        "醫療保證",
        "財運保證",
        "算命師",
        "大師解盤",
        "限時解鎖",
        "錯過今日",
    ]

    // MARK: - Phase resolution

    /// Map UI flags to a ritual phase (testable; no StoreKit).
    static func phase(
        isLoading: Bool,
        ritualComplete: Bool,
        leadReadable: Bool,
        depthExpanded: Bool
    ) -> Phase {
        if ritualComplete { return .afterComplete }
        if isLoading { return .loading }
        if depthExpanded { return .expanding }
        if leadReadable { return .leadVisible }
        return .beforeComplete
    }

    /// Mid-ritual phases where interrupting sheets are forbidden.
    static func isMidRitual(_ phase: Phase) -> Bool {
        switch phase {
        case .loading, .leadVisible, .expanding, .beforeComplete:
            return true
        case .afterComplete:
            return false
        }
    }

    // MARK: - Gate

    /// Whether a presenter may interrupt the Daily surface.
    ///
    /// - `allowsInterrupt == false` while ritual ∈ {loading, leadVisible, expanding, beforeComplete}
    /// - Allowed: `afterCompleteSoftAsk` or `userTappedPremiumDepth` when not already Premium
    /// - Never: cold-open / mid-scroll / timed auto pop
    static func allowsInterrupt(
        phase: Phase,
        intent: Intent,
        isPremium: Bool
    ) -> Bool {
        if isPremium { return false }
        switch intent {
        case .autoColdOpen, .autoMidScroll, .timedPop:
            return false
        case .afterCompleteSoftAsk:
            return phase == .afterComplete
        case .userTappedPremiumDepth:
            // User-initiated Premium depth may open SoftPaywall even mid-scroll,
            // but never as an auto interrupt — the tap itself is the agency signal.
            return true
        }
    }

    /// Request a paywall / soft-upsell presentation.
    static func requestPresent(
        phase: Phase,
        intent: Intent,
        isPremium: Bool
    ) -> Decision {
        if allowsInterrupt(phase: phase, intent: intent, isPremium: isPremium) {
            return .allow
        }
        let reason: String
        if isPremium {
            reason = "already_premium"
        } else if intent == .timedPop {
            reason = "timed_pop_forbidden"
        } else if intent == .autoColdOpen {
            reason = "cold_open_forbidden"
        } else if intent == .autoMidScroll || isMidRitual(phase) {
            reason = "mid_ritual"
        } else {
            reason = "phase_intent_mismatch"
        }
        return .block(reason: reason)
    }

    /// Happy-path free ritual: no SoftPaywall modal while completing to 「今日已讀」.
    static func happyPathPaywallPresentations(
        attempts: [(phase: Phase, intent: Intent)],
        isPremium: Bool = false
    ) -> (allowed: Int, blockedMidRitual: Int) {
        var allowed = 0
        var blocked = 0
        for attempt in attempts {
            switch requestPresent(phase: attempt.phase, intent: attempt.intent, isPremium: isPremium) {
            case .allow:
                allowed += 1
            case .block(let reason):
                if reason == "mid_ritual"
                    || attempt.intent == .autoColdOpen
                    || attempt.intent == .autoMidScroll
                    || attempt.intent == .timedPop {
                    blocked += 1
                }
            }
        }
        return (allowed, blocked)
    }

    // MARK: - Soft upsell persistence

    static func softUpsellDismissedDay(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: softUpsellDismissedDayKey)
    }

    static func softUpsellShownDay(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: softUpsellShownDayKey)
    }

    static func markSoftUpsellShown(dayKey: String, defaults: UserDefaults = .standard) {
        defaults.set(dayKey, forKey: softUpsellShownDayKey)
    }

    static func markSoftUpsellDismissed(dayKey: String, defaults: UserDefaults = .standard) {
        defaults.set(dayKey, forKey: softUpsellDismissedDayKey)
    }

    /// Whether the optional post-「今日已讀」 soft upsell may surface.
    static func shouldShowSoftUpsell(
        ritualComplete: Bool,
        isPremium: Bool,
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        guard ritualComplete else { return false }
        guard !isPremium else { return false }
        guard softUpsellDismissedDay(defaults: defaults) != dayKey else { return false }
        // One automatic soft upsell per local day.
        guard softUpsellShownDay(defaults: defaults) != dayKey else { return false }
        let decision = requestPresent(
            phase: .afterComplete,
            intent: .afterCompleteSoftAsk,
            isPremium: false
        )
        return decision == .allow
    }

    /// True when copy contains a banned fear / FOMO / marketplace fragment.
    static func containsBannedFragment(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedCopyFragments.contains { fragment in
            text.contains(fragment) || lower.contains(fragment.lowercased())
        }
    }
}

/// Bilingual copy for the optional post-ritual soft upsell (benefit-forward).
enum DailyRitualSoftUpsellCopy {
    static let headlineZh = "想看更深的時間軸？"
    static let headlineEn = "Want deeper timelines?"
    static let bodyZh = "星命版展開完整大運／流年、更多合盤名額與 AI 對讀——本命盤與今日一句永遠免費。"
    static let bodyEn = "Premium unlocks full 大運／流年, more 合盤 slots, and deeper AI reads — natal charts and today’s lead stay free."
    static let primaryCTAZh = "了解星命版"
    static let primaryCTAEn = "Explore Premium"
    static let dismissCTAZh = "維持免費"
    static let dismissCTAEn = "Stay free"
    /// Explicit Premium label for locked depth controls (NS-116 / NS-42).
    static let premiumDepthLabelZh = "星命版"
    static let premiumDepthLabelEn = "Premium"

    struct Resolved {
        let headline: String
        let body: String
        let primaryCTA: String
        let dismissCTA: String
    }

    static func resolve(language: AppPreferencesStore.Language) -> Resolved {
        switch language {
        case .en:
            return Resolved(
                headline: headlineEn,
                body: bodyEn,
                primaryCTA: primaryCTAEn,
                dismissCTA: dismissCTAEn
            )
        case .zhHant:
            return Resolved(
                headline: headlineZh,
                body: bodyZh,
                primaryCTA: primaryCTAZh,
                dismissCTA: dismissCTAZh
            )
        }
    }
}
