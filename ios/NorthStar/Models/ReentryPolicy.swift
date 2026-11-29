import Foundation

/// Unified quiet-gap / Pause re-entry bands for Home/Daily cold opens
/// (NS-65 / NS-71 / NS-124).
///
/// - ``none`` — open normally
/// - ``pauseResume`` — NS-124 post-Pause 「暫停結束」 sheet (supersedes gap policies)
/// - ``shortGap`` — NS-65 kind welcome-back with ≤3 calm highlights (default ≥2 days)
/// - ``longGap`` — NS-71 episodic today-only sheet (default ≥14 days; no catch-up bullets)
///
/// Thresholds are configurable without forking detection. Mid-quiet (NS-139) may
/// extend this enum later; keep band math here as the single source of truth.
enum ReentryBand: String, Equatable, Sendable {
    case none
    case pauseResume
    case shortGap
    case longGap
}

/// Routes returning users to the right re-entry surface after a `daily_open` gap
/// or intentional Pause end.
enum ReentryPolicy {
    /// Short quiet threshold in local calendar days (NS-65 default).
    static let shortGapDays = WelcomeBackPolicy.defaultQuietDays

    /// Long episodic threshold in local calendar days (NS-71 acceptance default: 14).
    static let longGapDays = 14

    /// Resolve the re-entry band from a calendar-day silence gap.
    ///
    /// - Parameters:
    ///   - gapDays: Local civil days between last `daily_open` and today (`nil` = unknown / first open).
    ///   - pendingPauseWelcome: When Pause (NS-70) just ended, prefer NS-124 Pause-resume
    ///     over NS-65 / NS-71 gap sheets for that one-shot open.
    static func band(
        gapDays: Int?,
        pendingPauseWelcome: Bool = false
    ) -> ReentryBand {
        // NS-124 — intentional Pause resume supersedes accidental quiet-gap policies.
        if pendingPauseWelcome {
            return .pauseResume
        }
        // First-ever open — not a return.
        guard let gapDays else {
            return .none
        }
        if gapDays >= longGapDays {
            return .longGap
        }
        if gapDays >= shortGapDays {
            return .shortGap
        }
        return .none
    }

    /// Whether a sheet should present once for this return day.
    static func shouldShow(
        lastOpenDayKey: String?,
        todayKey: String,
        alreadyShownForReturnDay: String?,
        pendingPauseWelcome: Bool = false,
        shortGapDays: Int = shortGapDays,
        longGapDays: Int = longGapDays,
        calendar: Calendar = .current
    ) -> ReentryBand {
        // Pause-resume is one-shot per episode — not gated by welcome-back shown day.
        if pendingPauseWelcome {
            return .pauseResume
        }
        if alreadyShownForReturnDay == todayKey {
            return .none
        }
        let gap: Int?
        if let lastOpenDayKey, !lastOpenDayKey.isEmpty {
            gap = WelcomeBackPolicy.daysBetween(
                lastOpenDayKey: lastOpenDayKey,
                todayKey: todayKey,
                calendar: calendar
            )
        } else {
            gap = nil
        }
        guard let gap else {
            return .none
        }
        if gap >= longGapDays { return .longGap }
        if gap >= shortGapDays { return .shortGap }
        return .none
    }

    /// Evaluate against persisted last-open / shown keys (production path).
    static func evaluate(
        now: Date = .now,
        pendingPauseWelcome: Bool = false,
        shortGapDays: Int = shortGapDays,
        longGapDays: Int = longGapDays,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) -> ReentryBand {
        let today = WelcomeBackPolicy.dayKey(for: now, calendar: calendar)
        return shouldShow(
            lastOpenDayKey: WelcomeBackPolicy.lastDailyOpenDay(defaults: defaults),
            todayKey: today,
            alreadyShownForReturnDay: WelcomeBackPolicy.shownForReturnDay(defaults: defaults),
            pendingPauseWelcome: pendingPauseWelcome,
            shortGapDays: shortGapDays,
            longGapDays: longGapDays,
            calendar: calendar
        )
    }

    /// Calendar-day silence since last `daily_open` (for analytics / copy).
    static func silenceDays(
        now: Date = .now,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) -> Int? {
        let today = WelcomeBackPolicy.dayKey(for: now, calendar: calendar)
        guard let last = WelcomeBackPolicy.lastDailyOpenDay(defaults: defaults) else {
            return nil
        }
        return WelcomeBackPolicy.daysBetween(
            lastOpenDayKey: last,
            todayKey: today,
            calendar: calendar
        )
    }
}
