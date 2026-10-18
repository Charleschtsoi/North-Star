import Foundation

/// Quiet-period re-entry policy for a kind welcome-back sheet (NS-65).
///
/// Detects gaps in `daily_open` (local calendar day keys) without shame streaks.
/// Threshold `N` defaults to 2 missed days. Long gaps (≥14) route via ``ReentryPolicy``
/// to the NS-71 episodic sheet instead of this short-gap catch-up surface.
enum WelcomeBackPolicy {
    /// Configurable quiet-period length in local calendar days (acceptance default: 2).
    static let defaultQuietDays = 2

    /// UserDefaults key for the last local day that recorded a Daily open (`yyyy-MM-dd`).
    static let lastDailyOpenDayKey = "northstar.welcomeBack.lastDailyOpenDay"

    /// UserDefaults key for the return day when the sheet was already shown once.
    static let shownForReturnDayKey = "northstar.welcomeBack.shownForReturnDay"

    /// Local civil day key (`yyyy-MM-dd`) — ritual calendar, not UTC.
    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 0
        let m = comps.month ?? 0
        let d = comps.day ?? 0
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    /// Calendar-day distance between two local day keys (DST-safe; never raw millisecond day math).
    ///
    /// Returns `nil` when either key cannot be parsed.
    static func daysBetween(
        lastOpenDayKey: String,
        todayKey: String,
        calendar: Calendar = .current
    ) -> Int? {
        guard let last = parseDayKey(lastOpenDayKey, calendar: calendar),
              let today = parseDayKey(todayKey, calendar: calendar)
        else { return nil }
        let start = calendar.startOfDay(for: last)
        let end = calendar.startOfDay(for: today)
        return calendar.dateComponents([.day], from: start, to: end).day
    }

    /// Whether a quiet period of at least `quietDays` has elapsed since last `daily_open`.
    static func isQuietPeriod(
        lastOpenDayKey: String?,
        todayKey: String,
        quietDays: Int = defaultQuietDays,
        calendar: Calendar = .current
    ) -> Bool {
        guard let lastOpenDayKey, !lastOpenDayKey.isEmpty else {
            // First-ever open — not a return from quiet; skip welcome-back.
            return false
        }
        guard let gap = daysBetween(
            lastOpenDayKey: lastOpenDayKey,
            todayKey: todayKey,
            calendar: calendar
        ) else {
            return false
        }
        return gap >= quietDays
    }

    /// Whether the sheet should present once for this return day.
    static func shouldShow(
        lastOpenDayKey: String?,
        todayKey: String,
        alreadyShownForReturnDay: String?,
        quietDays: Int = defaultQuietDays,
        calendar: Calendar = .current
    ) -> Bool {
        guard isQuietPeriod(
            lastOpenDayKey: lastOpenDayKey,
            todayKey: todayKey,
            quietDays: quietDays,
            calendar: calendar
        ) else {
            return false
        }
        // Once per return day — sheet, not a nag loop.
        if alreadyShownForReturnDay == todayKey {
            return false
        }
        return true
    }

    // MARK: - Persistence

    static func lastDailyOpenDay(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: lastDailyOpenDayKey)
    }

    static func recordDailyOpen(
        on date: Date = .now,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) {
        defaults.set(dayKey(for: date, calendar: calendar), forKey: lastDailyOpenDayKey)
    }

    static func shownForReturnDay(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: shownForReturnDayKey)
    }

    static func markShown(
        forReturnDay todayKey: String,
        defaults: UserDefaults = .standard
    ) {
        defaults.set(todayKey, forKey: shownForReturnDayKey)
    }

    /// Evaluate + optionally mark shown. Pure decision uses injected keys for tests.
    static func evaluate(
        now: Date = .now,
        quietDays: Int = defaultQuietDays,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) -> Bool {
        let today = dayKey(for: now, calendar: calendar)
        return shouldShow(
            lastOpenDayKey: lastDailyOpenDay(defaults: defaults),
            todayKey: today,
            alreadyShownForReturnDay: shownForReturnDay(defaults: defaults),
            quietDays: quietDays,
            calendar: calendar
        )
    }

    // MARK: - Internals

    private static func parseDayKey(_ key: String, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var comps = DateComponents()
        comps.year = parts[0]
        comps.month = parts[1]
        comps.day = parts[2]
        comps.hour = 12 // noon-safe against DST edges
        return calendar.date(from: comps)
    }
}

/// Content for the welcome-back catch-up sheet (NS-65).
struct WelcomeBackContent: Equatable, Sendable {
    /// Short summary of today's guidance (headline).
    let todaySummary: String
    /// Optional supporting body line (truncated).
    let todayBody: String?
    /// Calm highlights since the user left — max 3; never shame/streak guilt.
    let highlights: [String]
    /// Quiet gap in local days (for analytics only; not shown as "missed").
    let quietDays: Int
    /// Local day key for this return.
    let returnDayKey: String

    /// Acceptance: at most three highlight bullets.
    static let maxHighlights = 3
}

/// Builds kind, non-punitive welcome-back copy (NS-65).
enum WelcomeBackCopy {
    /// Whether copy contains punitive streak / shame phrasing (NS-65 ethical ban).
    static func containsBannedShame(_ text: String) -> Bool {
        let lowered = text.lowercased()
        if lowered.contains("streak broken") || lowered.contains("broken streak") {
            return true
        }
        if lowered.contains("shame") { return true }
        // Traditional Chinese guilt / streak-break tropes.
        let zhFragments = ["斷" + "簽", "破" + "功", "錯" + "過運勢", "你又缺席", "你沒來", "懲" + "罰"]
        return zhFragments.contains { text.contains($0) }
    }

    static func build(
        guidance: DailyGuidance,
        quietDays: Int,
        returnDayKey: String,
        language: AppPreferencesStore.Language = .zhHant
    ) -> WelcomeBackContent {
        let summary = guidance.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = guidance.body.trimmingCharacters(in: .whitespacesAndNewlines)
        let truncatedBody: String? = {
            guard !body.isEmpty else { return nil }
            if body.count <= 80 { return body }
            let idx = body.index(body.startIndex, offsetBy: 80)
            return String(body[..<idx]) + "…"
        }()

        var bullets: [String] = []
        // Soft presence — never "you broke your streak".
        if language == .en {
            bullets.append("北辰 stayed quiet with you — nothing to catch up as debt.")
            if let pillar = guidance.dayPillarLabel, !pillar.isEmpty {
                bullets.append("Today's 流日 pillar: \(pillar).")
            }
            bullets.append("Today's guidance is ready whenever you are.")
        } else {
            bullets.append("這幾天北辰都在，沒有進度要追。")
            if let pillar = guidance.dayPillarLabel, !pillar.isEmpty {
                bullets.append("今日流日：\(pillar)。")
            }
            bullets.append("今天的一句已經為你準備好了。")
        }

        let capped = Array(bullets.prefix(WelcomeBackContent.maxHighlights))
        return WelcomeBackContent(
            todaySummary: summary.isEmpty
                ? (language == .en ? "Today's guidance is ready." : "今天的指引已就緒。")
                : summary,
            todayBody: truncatedBody,
            highlights: capped,
            quietDays: quietDays,
            returnDayKey: returnDayKey
        )
    }

    /// Localization keys for sheet chrome.
    enum Keys {
        static let title = "welcome_back.title"
        static let subtitle = "welcome_back.subtitle"
        static let highlightsHeading = "welcome_back.highlights"
        static let primaryCTA = "welcome_back.primary_cta"
    }

    private static let zhHant: [String: String] = [
        Keys.title: "歡迎回來",
        Keys.subtitle: "沒有落下什麼——只是今天的一句。",
        Keys.highlightsHeading: "離開這段時間",
        Keys.primaryCTA: "看看今天",
    ]

    private static let en: [String: String] = [
        Keys.title: "Welcome back",
        Keys.subtitle: "Nothing owed — just today's line.",
        Keys.highlightsHeading: "While you were away",
        Keys.primaryCTA: "See today",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }
}
