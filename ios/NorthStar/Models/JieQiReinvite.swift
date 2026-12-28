import Foundation

/// One 「節氣新氣」 invite payload (NS-152).
///
/// Seasonal weather framing — names the term + calm today-only guidance.
/// Never counts missed days, never fear 忌, never paywall-first.
struct JieQiReinviteContent: Equatable, Sendable {
    /// Stable term key (`YYYY-MM-DD#index`) for ≤1 invite / 節氣 cap.
    let termId: String
    /// 節氣 name (e.g. 立春 / 雨水).
    let termNameZh: String
    /// Optional 日主·命宮 identity (never required).
    let identityLine: String?
    /// 「{節氣}到了 · 今日新氣」.
    let headline: String
    /// One calm life-guidance line.
    let calmLine: String
    /// Today's Daily headline (anticipation of *today*).
    let todaySummary: String
    /// Local silence gap (analytics only; never shown as "left N days").
    let quietDays: Int
}

/// Soft copy + bans for 「節氣新氣」 (NS-152 / NS-51).
enum JieQiReinviteCopy {
    /// Ethical ban fragments — absence guilt / streak / fear 忌 / paywall.
    static let bannedFragments: [String] = [
        "錯過了",
        "離開了",
        "你已離開",
        "斷簽",
        "破功",
        "連續打卡",
        "streak",
        "missed",
        "days away",
        "大凶",
        "化忌入",
        "保證",
        "必賺",
        "解鎖完整",
        "訂閱才能",
        "paywall",
        "FOMO",
        "再不打開",
        "錯過運勢",
    ]

    static func containsBanned(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return bannedFragments.contains { fragment in
            if fragment.allSatisfy(\.isASCII) {
                return lowered.contains(fragment.lowercased())
            }
            return text.contains(fragment)
        }
    }

    static func headline(termNameZh: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let name = termNameZh.trimmingCharacters(in: .whitespacesAndNewlines)
        let term = name.isEmpty ? (language == .en ? "a new solar term" : "節氣") : name
        if language == .en {
            return "\(term) is here · fresh air for today"
        }
        return "\(term)到了 · 今日新氣"
    }

    static func calmLine(termNameZh: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let name = termNameZh.trimmingCharacters(in: .whitespacesAndNewlines)
        let term = name.isEmpty ? (language == .en ? "This season" : "節氣") : name
        if language == .en {
            return "\(term) turns — keep your energy for today."
        }
        return "\(term)換氣——把力氣留給今天就好。"
    }

    static func build(
        term: JieQiCalendar.SolarTermBoundary,
        identityLine: String?,
        guidance: DailyGuidance,
        quietDays: Int,
        language: AppPreferencesStore.Language = .zhHant
    ) -> JieQiReinviteContent {
        let identity = identityLine?.trimmingCharacters(in: .whitespacesAndNewlines)
        let summary = guidance.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        return JieQiReinviteContent(
            termId: term.termId,
            termNameZh: term.nameZh,
            identityLine: (identity?.isEmpty == false) ? identity : nil,
            headline: headline(termNameZh: term.nameZh, language: language),
            calmLine: calmLine(termNameZh: term.nameZh, language: language),
            todaySummary: summary.isEmpty
                ? (language == .en ? "Today's guidance is ready." : "今天的指引已就緒。")
                : summary,
            quietDays: quietDays
        )
    }

    enum Keys {
        static let title = "jieqi_reinvite.title"
        static let primaryCTA = "jieqi_reinvite.primary_cta"
        static let secondaryCTA = "jieqi_reinvite.secondary_cta"
    }

    private static let zhHant: [String: String] = [
        Keys.title: "節氣新氣",
        Keys.primaryCTA: "今日指引",
        Keys.secondaryCTA: "稍後",
    ]

    private static let en: [String: String] = [
        Keys.title: "Seasonal fresh air",
        Keys.primaryCTA: "Today's guidance",
        Keys.secondaryCTA: "Later",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }
}

/// Eligibility + persistence for solar-term soft re-invite (NS-152).
///
/// Detects `newSolarTermSinceLastOpen` via NS-06 boundaries + last `daily_open`.
/// Cap: ≤1 outbound invite per 節氣. Pause (NS-70) excluded.
enum JieQiReinvitePolicy {
    /// Quiet gap in local calendar days (acceptance default: 7).
    static let quietDaysDefault = 7

    /// UserDefaults — last term id that already received an outbound invite.
    static let invitedTermIdKey = "northstar.jieqiReinvite.invitedTermId"
    /// UserDefaults — day key when in-app sheet was shown for the current invite.
    static let shownForTermIdKey = "northstar.jieqiReinvite.shownTermId"
    /// UserDefaults — push already sent for this term id.
    static let pushSentTermIdKey = "northstar.jieqiReinvite.pushSentTermId"

    /// Whether a new 節氣 began after the last Daily open.
    static func newSolarTermSinceLastOpen(
        lastOpenAt: Date,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> JieQiCalendar.SolarTermBoundary? {
        guard let previous = JieQiCalendar.currentSolarTerm(at: lastOpenAt, calendar: calendar),
              let current = JieQiCalendar.currentSolarTerm(at: now, calendar: calendar)
        else { return nil }
        if previous.termId == current.termId { return nil }
        return current
    }

    /// Core eligibility (quiet ≥ N + term crossed + not Pause + not reactivation-quiet + not already invited).
    static func evaluate(
        lastOpenDayKey: String?,
        todayKey: String,
        lastOpenAt: Date?,
        now: Date = .now,
        isPaused: Bool = false,
        alreadyInvitedTermId: String? = nil,
        quietDays: Int = quietDaysDefault,
        morningNudgeSameDay: Bool = false,
        reactivationQuietActive: Bool = false,
        calendar: Calendar = .current
    ) -> (eligible: Bool, term: JieQiCalendar.SolarTermBoundary?, quietDays: Int, reason: String) {
        if isPaused {
            return (false, nil, 0, "paused")
        }
        // NS-153 — after ignored re-activation touches, suppress 節氣 outbound.
        if reactivationQuietActive {
            return (false, nil, 0, "reactivation_quiet")
        }
        guard let lastOpenDayKey, !lastOpenDayKey.isEmpty, let lastOpenAt else {
            return (false, nil, 0, "no_prior_open")
        }
        guard let gap = WelcomeBackPolicy.daysBetween(
            lastOpenDayKey: lastOpenDayKey,
            todayKey: todayKey,
            calendar: calendar
        ), gap >= quietDays else {
            let g = WelcomeBackPolicy.daysBetween(
                lastOpenDayKey: lastOpenDayKey,
                todayKey: todayKey,
                calendar: calendar
            ) ?? 0
            return (false, nil, g, "not_quiet")
        }
        guard let term = newSolarTermSinceLastOpen(
            lastOpenAt: lastOpenAt,
            now: now,
            calendar: calendar
        ) else {
            return (false, nil, gap, "same_term")
        }
        if alreadyInvitedTermId == term.termId {
            return (false, term, gap, "already_invited")
        }
        if morningNudgeSameDay {
            return (false, term, gap, "morning_nudge_stack")
        }
        return (true, term, gap, "eligible")
    }

    /// Prefer 節氣-framed welcome over generic mid/long/short gap sheets.
    static func preferOverGapBand(_ band: ReentryBand) -> Bool {
        switch band {
        case .midQuiet, .longGap, .shortGap:
            return true
        case .none, .pauseResume:
            return false
        }
    }

    // MARK: - Persistence

    static func invitedTermId(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: invitedTermIdKey)
    }

    static func markInvited(termId: String, defaults: UserDefaults = .standard) {
        defaults.set(termId, forKey: invitedTermIdKey)
    }

    static func shownTermId(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: shownForTermIdKey)
    }

    static func markShown(termId: String, defaults: UserDefaults = .standard) {
        defaults.set(termId, forKey: shownForTermIdKey)
        markInvited(termId: termId, defaults: defaults)
    }

    static func pushSentTermId(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: pushSentTermIdKey)
    }

    static func markPushSent(termId: String, defaults: UserDefaults = .standard) {
        defaults.set(termId, forKey: pushSentTermIdKey)
        markInvited(termId: termId, defaults: defaults)
    }

    /// Noon on a local day key — stable probe for term-crossing without needing the exact open instant.
    static func noon(onDayKey dayKey: String, calendar: Calendar = .current) -> Date? {
        let parts = dayKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var comps = DateComponents()
        comps.year = parts[0]
        comps.month = parts[1]
        comps.day = parts[2]
        comps.hour = 12
        comps.minute = 0
        return calendar.date(from: comps)
    }

    /// Production evaluation against WelcomeBack + Pause + invite cap.
    static func evaluateLive(
        now: Date = .now,
        quietDays: Int = quietDaysDefault,
        morningNudgeSameDay: Bool = false,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) -> (eligible: Bool, term: JieQiCalendar.SolarTermBoundary?, quietDays: Int, reason: String) {
        let today = WelcomeBackPolicy.dayKey(for: now, calendar: calendar)
        let lastDay = WelcomeBackPolicy.lastDailyOpenDay(defaults: defaults)
        let lastAt = lastDay.flatMap { noon(onDayKey: $0, calendar: calendar) }
        return evaluate(
            lastOpenDayKey: lastDay,
            todayKey: today,
            lastOpenAt: lastAt,
            now: now,
            isPaused: GuidancePauseSettings.isPaused,
            alreadyInvitedTermId: invitedTermId(defaults: defaults),
            quietDays: quietDays,
            morningNudgeSameDay: morningNudgeSameDay,
            reactivationQuietActive: ReactivationQuietSettings.shouldSkipReactivationOutbound(),
            calendar: calendar
        )
    }

    /// Whether the in-app sheet should present (eligible + not yet shown for this term).
    static func shouldShowInApp(
        now: Date = .now,
        quietDays: Int = quietDaysDefault,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) -> (show: Bool, term: JieQiCalendar.SolarTermBoundary?, quietDays: Int) {
        let result = evaluateLive(
            now: now,
            quietDays: quietDays,
            morningNudgeSameDay: false,
            defaults: defaults,
            calendar: calendar
        )
        guard result.eligible, let term = result.term else {
            return (false, result.term, result.quietDays)
        }
        if shownTermId(defaults: defaults) == term.termId {
            return (false, term, result.quietDays)
        }
        return (true, term, result.quietDays)
    }

    /// Whether a Passive push may be scheduled (opt-in path; no morning stack).
    static func shouldSchedulePush(
        now: Date = .now,
        quietDays: Int = quietDaysDefault,
        morningNudgeSameDay: Bool,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) -> (schedule: Bool, term: JieQiCalendar.SolarTermBoundary?, quietDays: Int) {
        let result = evaluateLive(
            now: now,
            quietDays: quietDays,
            morningNudgeSameDay: morningNudgeSameDay,
            defaults: defaults,
            calendar: calendar
        )
        guard result.eligible, let term = result.term else {
            return (false, result.term, result.quietDays)
        }
        if pushSentTermId(defaults: defaults) == term.termId {
            return (false, term, result.quietDays)
        }
        return (true, term, result.quietDays)
    }
}
