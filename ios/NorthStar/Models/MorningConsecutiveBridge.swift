import Foundation

/// NS-127 — consecutive-day soft bridge 「昨日已收 · 今日新氣」 (no streak).
///
/// On the first open of local day N, when day N−1 completed the morning ritual
/// (NS-78) and no NS-65 / NS-139 / NS-71 / NS-98 / NS-124 surface claims the open, show a
/// one-breath acknowledgment then today’s Daily. Continuity is acknowledgment,
/// never a breakable chain.
enum MorningConsecutiveBridge {
    /// Analytics event (NS-50; outside `coreFunnel`). Boolean props only — no streak length.
    static let analyticsEventName = "morning_consecutive_bridge_shown"

    /// Persist the local day the bridge already painted (avoid same-day repeat).
    static let shownDayKey = "northstar.morningBridge.shownDay"

    /// Day claimed by NS-65 / NS-139 / NS-71 / NS-124 re-entry sheets — bridge must not also fire.
    static let reentryClaimedDayKey = "northstar.morningBridge.reentryClaimedDay"

    /// Auto-clear duration (seconds) when the user does not scroll away first.
    static let autoClearSeconds: TimeInterval = 2.0

    /// Forbidden UI / copy fragments — streak / chain / red urgency (AC + ethical charter).
    static let bannedUIFragments: [String] = [
        "streak",
        "Day 12",
        "day 12",
        "連續天數",
        "別斷簽",
        "don't break the chain",
        "dont break the chain",
        "break the chain",
        "斷簽",
        "破功",
        "火焰",
        "趕緊回來",
        "你又缺席",
        "錯過昨天",
        "red X",
        "XP",
    ]

    // MARK: - Day keys

    /// Local calendar day key `yyyy-MM-dd` (aligns with NS-78 / NS-113).
    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        MorningRitualStore.dayKey(for: date, calendar: calendar)
    }

    /// Previous local civil day key relative to `todayKey`.
    static func previousDayKey(
        todayKey: String,
        calendar: Calendar = .current
    ) -> String? {
        guard let today = parseDayKey(todayKey, calendar: calendar),
              let previous = calendar.date(byAdding: .day, value: -1, to: today)
        else { return nil }
        return dayKey(for: previous, calendar: calendar)
    }

    // MARK: - Decision

    /// Whether the consecutive-day bridge should present for this Daily open.
    ///
    /// - Parameters:
    ///   - yesterdayComplete: NS-78 complete for day N−1.
    ///   - todayComplete: NS-78 complete for day N — if true, NS-98 owns the path.
    ///   - todayKey: Bound local day (`LocalCalendarDayStore` / NS-113).
    ///   - lastOpenDayKey: Last `daily_open` day before or including today.
    ///   - reentryClaimedDay: Day already claimed by NS-65 / NS-139 / NS-71 / NS-124.
    ///   - pendingPauseWelcome: NS-124 one-shot pending — Pause resume wins.
    ///   - bridgeShownDay: Day the bridge already painted (once per day).
    static func shouldShow(
        yesterdayComplete: Bool,
        todayComplete: Bool,
        todayKey: String,
        lastOpenDayKey: String?,
        reentryClaimedDay: String?,
        pendingPauseWelcome: Bool,
        bridgeShownDay: String?,
        shortGapDays: Int = ReentryPolicy.shortGapDays,
        calendar: Calendar = .current
    ) -> Bool {
        // Same-day re-open after complete → NS-98.
        if todayComplete { return false }
        // Yesterday incomplete → standard morning; zero guilt chrome.
        if !yesterdayComplete { return false }
        // Post-Pause resume owns the first open.
        if pendingPauseWelcome { return false }
        // Already painted today.
        if bridgeShownDay == todayKey { return false }
        // Gap sheets already claimed this return day.
        if reentryClaimedDay == todayKey { return false }

        // Gap ≥2 days → NS-65 / NS-139 / NS-71 win (even if somehow yesterday were complete).
        if let last = lastOpenDayKey, last != todayKey,
           let gap = WelcomeBackPolicy.daysBetween(
               lastOpenDayKey: last,
               todayKey: todayKey,
               calendar: calendar
           ),
           gap >= shortGapDays
        {
            return false
        }

        return true
    }

    /// Evaluate against persisted stores (production path).
    static func evaluate(
        now: Date = .now,
        pendingPauseWelcome: Bool = GuidancePauseSettings.showPauseResume,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) -> Bool {
        let today = dayKey(for: now, calendar: calendar)
        guard let yesterday = previousDayKey(todayKey: today, calendar: calendar) else {
            return false
        }
        return shouldShow(
            yesterdayComplete: MorningRitualStore.isComplete(dayKey: yesterday, defaults: defaults),
            todayComplete: MorningRitualStore.isComplete(dayKey: today, defaults: defaults),
            todayKey: today,
            lastOpenDayKey: WelcomeBackPolicy.lastDailyOpenDay(defaults: defaults),
            reentryClaimedDay: reentryClaimedDay(defaults: defaults),
            pendingPauseWelcome: pendingPauseWelcome,
            bridgeShownDay: shownDay(defaults: defaults),
            calendar: calendar
        )
    }

    // MARK: - Persistence

    static func shownDay(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: shownDayKey)
    }

    /// Persist that the bridge painted for `todayKey` (idempotent).
    static func markShown(forDay todayKey: String, defaults: UserDefaults = .standard) {
        defaults.set(todayKey, forKey: shownDayKey)
    }

    static func reentryClaimedDay(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: reentryClaimedDayKey)
    }

    /// Called when NS-65 / NS-139 / NS-71 / NS-124 present — suppresses the bridge for that day.
    static func markReentryClaimed(forDay todayKey: String, defaults: UserDefaults = .standard) {
        defaults.set(todayKey, forKey: reentryClaimedDayKey)
    }

    /// Analytics properties — boolean / day-key only; never a streak integer for UI.
    static func analyticsProps(dayKey: String) -> [String: String] {
        [
            "shown": "true",
            "day_key": dayKey,
        ]
    }

    // MARK: - Internals

    private static func parseDayKey(_ key: String, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var comps = DateComponents()
        comps.year = parts[0]
        comps.month = parts[1]
        comps.day = parts[2]
        comps.hour = 12
        return calendar.date(from: comps)
    }
}

/// Bilingual copy for the consecutive-day bridge (繁中 primary / EN secondary).
enum MorningConsecutiveBridgeCopy {
    static let lineZh = "昨日已收 · 今日新氣"
    static let lineEn = "Yesterday received · fresh air today"
    static let accessibilityHintZh = "輕輕帶過，接著看今日一句"
    static let accessibilityHintEn = "One calm breath, then today’s guidance"

    struct Resolved: Equatable, Sendable {
        let line: String
        let accessibilityHint: String
    }

    static func resolve(language: AppPreferencesStore.Language) -> Resolved {
        switch language {
        case .en:
            return Resolved(line: lineEn, accessibilityHint: accessibilityHintEn)
        case .zhHant:
            return Resolved(line: lineZh, accessibilityHint: accessibilityHintZh)
        }
    }

    /// Whether copy contains banned streak / urgency fragments.
    static func containsBanned(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return MorningConsecutiveBridge.bannedUIFragments.contains { fragment in
            if fragment.allSatisfy(\.isASCII) {
                return lowered.contains(fragment.lowercased())
            }
            return text.contains(fragment)
        }
    }
}
