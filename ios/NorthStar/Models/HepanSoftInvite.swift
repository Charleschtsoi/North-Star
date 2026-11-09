import Foundation

/// Soft invite to try 合盤 after first Daily value (NS-104).
///
/// Mirrors the NS-86 / NS-97 soft-surface pattern: post-value only, skippable,
/// capped, and never mid-onboarding. 「邀請」 routes into the NS-90 consent
/// invite composer (QR / share link) without requesting Contacts permission.
enum HepanSoftInvite {
    /// Analytics event names (mirrored on `AnalyticsEvent`).
    enum AnalyticsName {
        static let shown = "hepan_soft_invite_shown"
        static let accept = "hepan_soft_invite_accept"
        static let dismiss = "hepan_soft_invite_dismiss"
    }

    /// Maximum automatic soft invites before a manual 合盤 visit.
    static let maxAutomaticShows = 2
    /// Quiet days after 「稍後」 / dismiss before another automatic show.
    static let retryAfterDays = 7

    static let shownCountKey = "northstar.hepanSoftInvite.shownCount"
    /// Wall-clock of last soft invite presentation (timeIntervalSince1970).
    static let lastShownAtKey = "northstar.hepanSoftInvite.lastShownAt"
    /// User opened the 合盤 tab themselves (or accepted soft invite) — stop nagging.
    static let manualMatchVisitedKey = "northstar.hepanSoftInvite.manualMatchVisited"
    /// Permanently sealed after accept or after the show budget is exhausted.
    static let completedKey = "northstar.hepanSoftInvite.completed"

    /// Copy fragments banned on the soft-invite sheet (ranking / fear / paywall).
    static let bannedCopyFragments: [String] = [
        "你還沒合盤", "還沒合盤", "不合盤", "大凶", "錯過緣分",
        "排名", "落後", "再不", "必須", "升級", "訂閱", "Premium", "付費",
        "paywall", "streak", "friends are waiting", "incomplete",
    ]

    // MARK: - Persistence

    static func shownCount(defaults: UserDefaults = .standard) -> Int {
        defaults.integer(forKey: shownCountKey)
    }

    static func lastShownAt(defaults: UserDefaults = .standard) -> Date? {
        guard let raw = defaults.object(forKey: lastShownAtKey) as? TimeInterval else {
            return nil
        }
        return Date(timeIntervalSince1970: raw)
    }

    static func hasManualMatchVisit(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: manualMatchVisitedKey)
    }

    static func isCompleted(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: completedKey)
    }

    static func markCompleted(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: completedKey)
    }

    /// Record that the user opened 合盤 (manual visit or soft-invite accept).
    static func markManualMatchVisit(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: manualMatchVisitedKey)
        markCompleted(defaults: defaults)
    }

    // MARK: - Decision

    /// Whether the soft-invite sheet may present.
    ///
    /// Requires first Daily value (prefer 「今日已讀」), zero accepted friendships,
    /// no prior manual 合盤 visit, show count &lt; 2, and ≥7 days since last show.
    static func shouldShow(
        ritualComplete: Bool,
        acceptedFriendshipCount: Int,
        shownCount: Int,
        lastShownAt: Date?,
        manualMatchVisited: Bool,
        isCompleted: Bool,
        now: Date = .now,
        calendar: Calendar = .current,
        maxShows: Int = maxAutomaticShows,
        retryAfterDays: Int = retryAfterDays
    ) -> Bool {
        guard ritualComplete else { return false }
        guard acceptedFriendshipCount < 1 else { return false }
        guard !manualMatchVisited else { return false }
        guard !isCompleted else { return false }
        guard shownCount < maxShows else { return false }

        if let lastShownAt {
            guard let threshold = calendar.date(
                byAdding: .day,
                value: retryAfterDays,
                to: lastShownAt
            ) else {
                return false
            }
            return now >= threshold
        }
        return true
    }

    /// Evaluate using persisted keys + injected friendship count (testable).
    static func evaluate(
        ritualComplete: Bool,
        acceptedFriendshipCount: Int,
        now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Bool {
        shouldShow(
            ritualComplete: ritualComplete,
            acceptedFriendshipCount: acceptedFriendshipCount,
            shownCount: shownCount(defaults: defaults),
            lastShownAt: lastShownAt(defaults: defaults),
            manualMatchVisited: hasManualMatchVisit(defaults: defaults),
            isCompleted: isCompleted(defaults: defaults),
            now: now,
            calendar: calendar
        )
    }

    /// Record that the sheet was presented (increments count + last-shown stamp).
    static func recordPresented(
        at date: Date = .now,
        defaults: UserDefaults = .standard
    ) {
        let count = shownCount(defaults: defaults) + 1
        defaults.set(count, forKey: shownCountKey)
        defaults.set(date.timeIntervalSince1970, forKey: lastShownAtKey)
        if count >= maxAutomaticShows {
            markCompleted(defaults: defaults)
        }
    }

    /// 「邀請」 — seal soft path and hand off to NS-90 invite composer.
    ///
    /// Does **not** request Contacts permission.
    static func accept(defaults: UserDefaults = .standard) {
        markManualMatchVisit(defaults: defaults)
    }

    /// 「稍後」 / dismiss — keep quiet ≥7 days; seal when budget exhausted.
    static func dismiss(defaults: UserDefaults = .standard) {
        // Show count / lastShown already applied via `recordPresented`.
        if shownCount(defaults: defaults) >= maxAutomaticShows {
            markCompleted(defaults: defaults)
        }
    }
}

/// Bilingual copy bank for 合盤 soft invite (繁中 primary / EN secondary).
enum HepanSoftInviteCopy {
    static let headlineZh = "想和一位信任的人合盤看看相處節奏？"
    static let headlineEn = "Want to invite someone you trust for 合盤?"
    static let bodyZh = "看完今日指引後，可邀請一位好友一起看相處節奏——對方接受後才會合盤。"
    static let bodyEn = "After today’s guidance, invite one friend to see how you move together — they accept first."
    static let primaryCTAZh = "邀請"
    static let primaryCTAEn = "Invite"
    static let secondaryCTAZh = "稍後"
    static let secondaryCTAEn = "Later"

    struct Resolved {
        let headline: String
        let body: String
        let primaryCTA: String
        let secondaryCTA: String
    }

    static func resolve(language: AppPreferencesStore.Language) -> Resolved {
        switch language {
        case .en:
            return Resolved(
                headline: headlineEn,
                body: bodyEn,
                primaryCTA: primaryCTAEn,
                secondaryCTA: secondaryCTAEn
            )
        case .zhHant:
            return Resolved(
                headline: headlineZh,
                body: bodyZh,
                primaryCTA: primaryCTAZh,
                secondaryCTA: secondaryCTAZh
            )
        }
    }
}
