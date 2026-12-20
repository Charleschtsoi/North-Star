import Foundation

/// NS-145 — private 「這句留下」 bookmark of today’s 「今日一句」.
///
/// One immutable lead-line snapshot per ritual day-key. Local-only agency
/// memory — never auto-posts, never appears in 合盤, never a streak / XP leash.
enum DailyLineBookmark {
    /// Bookmarked lead text (immutable snapshot of 「今日一句」).
    static let lineKey = "northstar.dailyLineBookmark.bookmarkedDailyLine"
    /// Local calendar day (`yyyy-MM-dd`) the bookmark belongs to (NS-113).
    static let dayKeyKey = "northstar.dailyLineBookmark.dayKey"
    /// Day key already painted on NS-98 glance (one reshown per day).
    static let reshownDayKey = "northstar.dailyLineBookmark.reshownDay"
    /// Day key whose evening context was dismissed.
    static let eveningDismissedDayKey = "northstar.dailyLineBookmark.eveningDismissedDay"

    /// Analytics event names (mirrored on `AnalyticsEvent`; outside coreFunnel).
    enum AnalyticsName {
        static let set = "daily_line_bookmark_set"
        static let cleared = "daily_line_bookmark_cleared"
        static let reshown = "daily_line_bookmark_reshown"
    }

    /// Copy fragments banned on bookmark surfaces (guilt / streak / FOMO).
    static let bannedCopyFragments: [String] = [
        "你沒留下昨天",
        "你沒有留下",
        "斷了連續",
        "連續回來",
        "斷簽",
        "破功",
        "streak",
        "XP",
        "經驗值",
        "錯過",
        "欠了",
        "FOMO",
        "必須回來",
        "重新打開你留下的",
        "reopen your line",
        "you didn’t keep",
        "you didnt keep",
    ]

    // MARK: - Day keys

    /// Local day key — same format as NS-78 / NS-113 (`yyyy-MM-dd`).
    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        MorningRitualStore.dayKey(for: date, calendar: calendar)
    }

    // MARK: - Persistence

    /// Stored bookmark for a single day, or `nil` when unset / stale.
    struct Bookmark: Equatable, Sendable {
        let line: String
        let dayKey: String
    }

    /// Load bookmark if still valid for `today` (purges prior-day leftovers).
    static func load(
        today: String,
        defaults: UserDefaults = .standard
    ) -> Bookmark? {
        purgeIfRolledOver(today: today, defaults: defaults)
        guard let line = defaults.string(forKey: lineKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !line.isEmpty,
              let day = defaults.string(forKey: dayKeyKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !day.isEmpty,
              day == today else {
            return nil
        }
        return Bookmark(line: line, dayKey: day)
    }

    /// Whether today’s line is currently kept.
    static func isBookmarked(
        today: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        load(today: today, defaults: defaults) != nil
    }

    /// Kept lead for glance / evening context, or `nil`.
    static func keptLine(
        today: String,
        defaults: UserDefaults = .standard
    ) -> String? {
        load(today: today, defaults: defaults)?.line
    }

    /// Snapshot today’s lead. Max one line per day — overwrites same-day keep.
    @discardableResult
    static func set(
        _ raw: String?,
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bookmark? {
        let trimmed = (raw ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !dayKey.isEmpty else {
            clear(defaults: defaults)
            return nil
        }
        defaults.set(trimmed, forKey: lineKey)
        defaults.set(dayKey, forKey: dayKeyKey)
        // Fresh keep resets reshown / evening-dismiss latches for that day.
        if defaults.string(forKey: reshownDayKey) == dayKey {
            defaults.removeObject(forKey: reshownDayKey)
        }
        if defaults.string(forKey: eveningDismissedDayKey) == dayKey {
            defaults.removeObject(forKey: eveningDismissedDayKey)
        }
        return Bookmark(line: trimmed, dayKey: dayKey)
    }

    /// Toggle keep of `lead` for `dayKey`. Returns whether bookmarked after toggle.
    @discardableResult
    static func toggle(
        lead: String,
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        if isBookmarked(today: dayKey, defaults: defaults) {
            clear(defaults: defaults)
            return false
        }
        return set(lead, dayKey: dayKey, defaults: defaults) != nil
    }

    /// Clear bookmark — unbookmarks immediately.
    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: lineKey)
        defaults.removeObject(forKey: dayKeyKey)
        defaults.removeObject(forKey: reshownDayKey)
        defaults.removeObject(forKey: eveningDismissedDayKey)
    }

    /// Drop stale bookmarks whose day has rolled past `today`.
    static func purgeIfRolledOver(
        today: String,
        defaults: UserDefaults = .standard
    ) {
        guard let storedDay = defaults.string(forKey: dayKeyKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !storedDay.isEmpty else {
            return
        }
        if storedDay < today {
            clear(defaults: defaults)
        }
    }

    // MARK: - Glance reshown (NS-98)

    /// Whether glance may paint the kept line (once per day).
    static func shouldReshowOnGlance(
        today: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        guard keptLine(today: today, defaults: defaults) != nil else { return false }
        return defaults.string(forKey: reshownDayKey) != today
    }

    /// Mark first glance impression of the kept line.
    static func markReshown(
        today: String,
        defaults: UserDefaults = .standard
    ) {
        guard keptLine(today: today, defaults: defaults) != nil else { return }
        defaults.set(today, forKey: reshownDayKey)
    }

    // MARK: - Evening soft context (NS-66)

    /// Optional evening context — distinct from NS-140 authored seed.
    static func eveningContextLine(
        today: String,
        defaults: UserDefaults = .standard
    ) -> String? {
        guard keptLine(today: today, defaults: defaults) != nil else { return nil }
        if defaults.string(forKey: eveningDismissedDayKey) == today {
            return nil
        }
        return keptLine(today: today, defaults: defaults)
    }

    /// User dismissed evening kept-line context (bookmark itself remains).
    static func dismissEveningContext(
        today: String,
        defaults: UserDefaults = .standard
    ) {
        defaults.set(today, forKey: eveningDismissedDayKey)
    }

    // MARK: - Copy

    enum Copy {
        static let keepZh = "這句留下"
        static let keepEn = "Keep this line"
        static let keptZh = "已留下"
        static let keptEn = "Kept"
        static let glanceLabelZh = "你留下的一句"
        static let glanceLabelEn = "Your kept line"
        static let eveningLabelZh = "你留下的一句"
        static let eveningLabelEn = "Your kept line"
        static let eveningDismissZh = "先收起"
        static let eveningDismissEn = "Dismiss"
        static let a11yKeepHintZh = "把今日一句私下留下，稍後可再看"
        static let a11yKeepHintEn = "Privately keep today’s line to glance later"
        static let a11yClearHintZh = "清除今天留下的一句"
        static let a11yClearHintEn = "Clear today’s kept line"
    }

    static func keepLabel(language: AppPreferencesStore.Language) -> String {
        language == .en ? Copy.keepEn : Copy.keepZh
    }

    static func keptLabel(language: AppPreferencesStore.Language) -> String {
        language == .en ? Copy.keptEn : Copy.keptZh
    }

    static func glanceLabel(language: AppPreferencesStore.Language) -> String {
        language == .en ? Copy.glanceLabelEn : Copy.glanceLabelZh
    }

    static func eveningLabel(language: AppPreferencesStore.Language) -> String {
        language == .en ? Copy.eveningLabelEn : Copy.eveningLabelZh
    }

    // MARK: - Analytics privacy

    /// Props — length bucket + day only; never raw free-text / PII.
    static func lengthBucket(_ text: String) -> String {
        let n = text.count
        switch n {
        case 1...20: return "1-20"
        case 21...40: return "21-40"
        case 41...80: return "41-80"
        default: return n == 0 ? "0" : "80+"
        }
    }

    static func analyticsProps(
        line: String?,
        dayKey: String,
        surface: String,
        extra: [String: String] = [:]
    ) -> [String: String] {
        var props: [String: String] = [
            "surface": surface,
            "day_key": dayKey,
        ]
        if let line, !line.isEmpty {
            props["length_bucket"] = lengthBucket(line)
            props["state"] = "set"
        } else {
            props["state"] = "cleared"
        }
        for (k, v) in extra {
            props[k] = v
        }
        return props
    }
}
