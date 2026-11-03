import Foundation

/// Same-calendar-day re-open 「已收到」 glance after morning ritual complete (NS-98).
///
/// When `MorningRitualStore` marks today complete, cold/warm opens to 每日 show a
/// calm status glance — identity + one-line takeaway — instead of restarting the
/// unread Daily stack. Full Daily stays one intentional tap away.
enum SameDayReopenGlance {
    /// Analytics event name (ties NS-50; outside `coreFunnel`).
    static let analyticsEventName = "same_day_reopen_glance"

    /// UserDefaults prefix for offline takeaway cache (`…takeaway.{yyyy-MM-dd}`).
    static let takeawayPrefix = "northstar.sameDayGlance.takeaway."

    /// Forbidden UI / copy fragments on the glance path (AC + ethical charter).
    static let bannedUIFragments: [String] = [
        "streak",
        "連續回來",
        "斷簽",
        "回來完成",
        "come back to finish",
        "未讀",
        "missed",
        "badge",
        "paywall",
        "訂閱才能",
        "大吉",
        "大凶",
    ]

    // MARK: - Decision

    /// Whether the compact 「已收到」 glance should present instead of the full stack.
    ///
    /// - Parameters:
    ///   - ritualComplete: NS-78 `morning_ritual_complete` for the local calendar day.
    ///   - userExpanded: user already tapped 「展開今日」 this visit.
    ///   - forcedSectionDeepLink: notification / deep-link targeting a Daily section.
    static func shouldPresent(
        ritualComplete: Bool,
        userExpanded: Bool,
        forcedSectionDeepLink: Bool
    ) -> Bool {
        guard ritualComplete else { return false }
        guard !userExpanded else { return false }
        guard !forcedSectionDeepLink else { return false }
        return true
    }

    /// Local day key — same format as NS-78 (`yyyy-MM-dd`).
    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        MorningRitualStore.dayKey(for: date, calendar: calendar)
    }

    // MARK: - Offline takeaway cache

    /// Persist today’s primary one-line takeaway for offline re-open.
    static func cacheTakeaway(
        _ takeaway: String,
        dayKey: String,
        defaults: UserDefaults = .standard
    ) {
        let trimmed = takeaway.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        defaults.set(trimmed, forKey: takeawayPrefix + dayKey)
    }

    /// Cached takeaway for `dayKey`, if any.
    static func cachedTakeaway(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> String? {
        guard let raw = defaults.string(forKey: takeawayPrefix + dayKey) else {
            return nil
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Prefer live headline; fall back to same-day cache (offline / empty live).
    static func resolveTakeaway(
        liveHeadline: String?,
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> String {
        let live = (liveHeadline ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !live.isEmpty {
            cacheTakeaway(live, dayKey: dayKey, defaults: defaults)
            return live
        }
        return cachedTakeaway(dayKey: dayKey, defaults: defaults) ?? ""
    }
}

/// Bilingual copy for the same-day re-open glance (繁中 primary / EN secondary).
enum SameDayReopenGlanceCopy {
    static let softZh = "今日指引已收到。需要時再展開。"
    static let softEn = "Today’s guidance is with you. Expand only if you want."
    static let expandZh = "展開今日"
    static let expandEn = "Expand today"
    static let collapseZh = "回到已收到"
    static let collapseEn = "Back to received"
    static let titleZh = "已收到"
    static let titleEn = "Received"

    struct Resolved: Equatable, Sendable {
        let title: String
        let soft: String
        let expandCTA: String
        let collapseCTA: String
    }

    static func resolve(language: AppPreferencesStore.Language) -> Resolved {
        switch language {
        case .en:
            return Resolved(
                title: titleEn,
                soft: softEn,
                expandCTA: expandEn,
                collapseCTA: collapseEn
            )
        case .zhHant:
            return Resolved(
                title: titleZh,
                soft: softZh,
                expandCTA: expandZh,
                collapseCTA: collapseZh
            )
        }
    }
}
