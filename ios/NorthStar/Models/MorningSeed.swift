import Foundation

/// NS-140 — optional 「昨夜所念」 evening→morning anticipation handoff.
///
/// User-authored one-liner parked for tomorrow’s unread Daily first open.
/// Never a push payload, streak, score modifier, or paywall teaser.
enum MorningSeed {
    /// Pending seed text (local only).
    static let textKey = "northstar.morningSeed.text"
    /// Local calendar day (`yyyy-MM-dd`) the seed should greet.
    static let forDayKey = "northstar.morningSeed.forDay"
    /// Day key already impressed / auto-cleared (prevents re-show).
    static let shownDayKey = "northstar.morningSeed.shownDay"
    /// Lifetime: at least one NS-78 「今日已讀」 succeeded (soft-sheet gate).
    static let everCompletedKey = "northstar.morningSeed.everCompleted"
    /// Soft sheet presented at least once.
    static let offerShownKey = "northstar.morningSeed.offerShown"
    /// User chose 「先不用」 — seals automatic soft path.
    static let offerDismissedKey = "northstar.morningSeed.offerDismissed"

    /// Max grapheme length for 繁體中文 (AC: ≤40 字).
    static let maxZhLength = 40
    /// Max character length for English (AC: ≤80 chars).
    static let maxEnLength = 80

    /// Analytics event names (mirrored on `AnalyticsEvent`).
    enum AnalyticsName {
        static let set = "morning_seed_set"
        static let shown = "morning_seed_shown"
        static let dismissed = "morning_seed_dismissed"
        static let cleared = "morning_seed_cleared"
    }

    /// Copy fragments banned on seed surfaces (guilt / streak / FOMO).
    static let bannedCopyFragments: [String] = [
        "你忘了昨夜的約定",
        "斷了連續",
        "連續回來",
        "斷簽",
        "破功",
        "streak",
        "錯過",
        "欠了",
        "FOMO",
        "必須回來",
        "命運過期",
    ]

    // MARK: - Length

    /// Language-aware max length for the seed field.
    static func maxLength(for language: AppPreferencesStore.Language) -> Int {
        language == .en ? maxEnLength : maxZhLength
    }

    /// Trim + language-aware cap; empty → nil.
    static func normalize(
        _ raw: String?,
        language: AppPreferencesStore.Language = .zhHant
    ) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let capped = String(trimmed.prefix(maxLength(for: language)))
        return capped.isEmpty ? nil : capped
    }

    /// Length bucket for analytics — never raw free-text.
    static func lengthBucket(_ text: String) -> String {
        let n = text.count
        switch n {
        case 1...10: return "1-10"
        case 11...20: return "11-20"
        case 21...40: return "21-40"
        case 41...80: return "41-80"
        default: return n == 0 ? "0" : "80+"
        }
    }

    // MARK: - Day keys

    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 0
        let m = comps.month ?? 0
        let d = comps.day ?? 0
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    /// Tomorrow’s local day key (seed target when authored tonight).
    static func tomorrowDayKey(
        from date: Date = .now,
        calendar: Calendar = .current
    ) -> String {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: date) ?? date
        return dayKey(for: tomorrow, calendar: calendar)
    }

    // MARK: - Persistence

    /// Pending seed payload, or `nil` when unset / stale.
    struct Pending: Equatable, Sendable {
        let text: String
        let forDay: String
    }

    /// Load pending seed if still valid for a future or current day.
    static func loadPending(defaults: UserDefaults = .standard) -> Pending? {
        guard let text = defaults.string(forKey: textKey)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty,
              let forDay = defaults.string(forKey: forDayKey)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !forDay.isEmpty else {
            return nil
        }
        return Pending(text: text, forDay: forDay)
    }

    /// Whether any pending seed exists (may be for a future day).
    static func hasPending(defaults: UserDefaults = .standard) -> Bool {
        loadPending(defaults: defaults) != nil
    }

    /// Persist seed for a target morning day-key. Returns stored pending or nil.
    @discardableResult
    static func set(
        _ raw: String?,
        forDay: String,
        language: AppPreferencesStore.Language = .zhHant,
        defaults: UserDefaults = .standard
    ) -> Pending? {
        guard let normalized = normalize(raw, language: language) else {
            clear(defaults: defaults)
            return nil
        }
        defaults.set(normalized, forKey: textKey)
        defaults.set(forDay, forKey: forDayKey)
        // New seed resets shown latch for that day.
        if defaults.string(forKey: shownDayKey) == forDay {
            defaults.removeObject(forKey: shownDayKey)
        }
        return Pending(text: normalized, forDay: forDay)
    }

    /// Convenience: park seed for tomorrow’s local calendar day.
    @discardableResult
    static func setForTomorrow(
        _ raw: String?,
        language: AppPreferencesStore.Language = .zhHant,
        date: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Pending? {
        set(
            raw,
            forDay: tomorrowDayKey(from: date, calendar: calendar),
            language: language,
            defaults: defaults
        )
    }

    /// Clear pending seed — morning line disappears immediately.
    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: textKey)
        defaults.removeObject(forKey: forDayKey)
        defaults.removeObject(forKey: shownDayKey)
    }

    /// Drop stale seeds whose target day has already rolled past `today`.
    static func purgeIfRolledOver(
        today: String,
        defaults: UserDefaults = .standard
    ) {
        guard let pending = loadPending(defaults: defaults) else { return }
        if pending.forDay < today {
            clear(defaults: defaults)
        }
    }

    // MARK: - Morning presentation

    /// Seed text to show on unread Daily first-open for `today`, or nil.
    ///
    /// Requires: pending for today, not yet shown, ritual still unread.
    static func visibleText(
        today: String,
        ritualComplete: Bool,
        defaults: UserDefaults = .standard
    ) -> String? {
        purgeIfRolledOver(today: today, defaults: defaults)
        guard !ritualComplete else { return nil }
        guard let pending = loadPending(defaults: defaults),
              pending.forDay == today else {
            return nil
        }
        if defaults.string(forKey: shownDayKey) == today {
            return nil
        }
        return pending.text
    }

    /// Mark first morning impression — auto-clears the pending seed (one-shot).
    static func markShown(
        today: String,
        defaults: UserDefaults = .standard
    ) {
        guard let pending = loadPending(defaults: defaults),
              pending.forDay == today else {
            return
        }
        defaults.set(today, forKey: shownDayKey)
        // Auto-clear after first impression (AC).
        defaults.removeObject(forKey: textKey)
        defaults.removeObject(forKey: forDayKey)
    }

    /// Tap-dismiss: remove pending seed; latch so it won’t reappear today.
    static func dismiss(
        today: String,
        defaults: UserDefaults = .standard
    ) {
        defaults.removeObject(forKey: textKey)
        defaults.removeObject(forKey: forDayKey)
        defaults.set(today, forKey: shownDayKey)
    }

    // MARK: - Soft offer gate (post NS-78)

    static func hasEverCompleted(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: everCompletedKey)
    }

    static func markEverCompleted(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: everCompletedKey)
    }

    static func hasShownOffer(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: offerShownKey)
    }

    static func markOfferShown(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: offerShownKey)
    }

    static func hasDismissedOffer(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: offerDismissedKey)
    }

    /// 「先不用」 — seals automatic soft path (Settings / evening still editable).
    static func dismissOffer(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: offerDismissedKey)
        defaults.set(true, forKey: offerShownKey)
    }

    /// Whether the one-time soft sheet may present after first 「今日已讀」.
    static func shouldOffer(
        everCompleted: Bool,
        hasPendingSeed: Bool,
        offerDismissed: Bool,
        offerShown: Bool
    ) -> Bool {
        guard everCompleted else { return false }
        guard !hasPendingSeed else { return false }
        guard !offerDismissed else { return false }
        guard !offerShown else { return false }
        return true
    }

    static func evaluateOffer(
        ritualCompleteToday: Bool,
        defaults: UserDefaults = .standard
    ) -> Bool {
        if ritualCompleteToday {
            markEverCompleted(defaults: defaults)
        }
        return shouldOffer(
            everCompleted: hasEverCompleted(defaults: defaults) || ritualCompleteToday,
            hasPendingSeed: hasPending(defaults: defaults),
            offerDismissed: hasDismissedOffer(defaults: defaults),
            offerShown: hasShownOffer(defaults: defaults)
        )
    }

    // MARK: - Copy

    enum Copy {
        static let labelZh = "昨夜所念"
        static let labelEn = "Last night’s note"
        static let placeholderZh = "明天想慢一點開始…"
        static let placeholderEn = "Tomorrow, start a little slower…"
        static let eveningPromptZh = "留給明天一句（可選）"
        static let eveningPromptEn = "One line for tomorrow (optional)"
        static let saveZh = "留給明天"
        static let saveEn = "Save for tomorrow"
        static let dismissZh = "先不用"
        static let dismissEn = "Not now"
        static let sheetHeadlineZh = "留給明天一句？"
        static let sheetHeadlineEn = "Leave a line for tomorrow?"
        static let sheetBodyZh = "明早開啟每日時，這句會安靜出現一次——沒有推播、沒有連續壓力。"
        static let sheetBodyEn = "It greets you once on tomorrow’s Daily open — no push, no streak pressure."
        static let settingsSubtitleZh = "可選：清除尚未迎接的「昨夜所念」"
        static let settingsSubtitleEn = "Optional: clear a pending 「昨夜所念」 note"
        static let clearZh = "清除昨夜所念"
        static let clearEn = "Clear last-night note"
        static let unsetHintZh = "尚未留下 — 早晨維持原樣"
        static let unsetHintEn = "Unset — morning stays as it is"
        static let pendingPreviewPrefixZh = "將在 "
        static let pendingPreviewSuffixZh = " 清晨迎接"
        static let pendingPreviewPrefixEn = "Waiting for "
        static let pendingPreviewSuffixEn = " morning"
    }

    // MARK: - Analytics privacy

    /// Props — length bucket only; never raw free-text.
    static func analyticsProps(
        text: String?,
        surface: String,
        extra: [String: String] = [:]
    ) -> [String: String] {
        var props: [String: String] = ["surface": surface]
        if let text, !text.isEmpty {
            props["length_bucket"] = lengthBucket(text)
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
