import Foundation

/// NS-112 — one-breath 「今日可做」 micro-intent before 「今日已讀」.
///
/// Bridges NS-99 skim → NS-78 complete with a single optional agency action
/// drawn from NS-89 「可選」 items. Skip is first-class; never a habit tracker.
enum MorningMicroIntentCopy {
    /// Section / chip title (繁體中文).
    static let titleZh = "今日可做"
    /// Section / chip title (English).
    static let titleEn = "Today’s one step"
    /// Soft lead before the verb phrase (繁中).
    static let leadZh = "今天可選："
    /// Soft lead (EN).
    static let leadEn = "Today you might: "
    /// Explicit skip (繁中).
    static let skipZh = "略過"
    /// Explicit skip (EN).
    static let skipEn = "Skip"
    /// Glance crumb when a line was chosen (繁中).
    static let glancePrefixZh = "今日可做 · "
    /// Glance crumb (EN).
    static let glancePrefixEn = "Today’s step · "

    struct Resolved: Equatable, Sendable {
        let title: String
        let skip: String
        let glancePrefix: String
    }

    static func resolve(language: AppPreferencesStore.Language) -> Resolved {
        switch language {
        case .en:
            return Resolved(title: titleEn, skip: skipEn, glancePrefix: glancePrefixEn)
        case .zhHant:
            return Resolved(title: titleZh, skip: skipZh, glancePrefix: glancePrefixZh)
        }
    }
}

/// One soft micro-intent candidate for the morning skim (NS-112).
struct MorningMicroIntentCandidate: Equatable, Sendable, Identifiable {
    let id: String
    /// Raw agency verb phrase from NS-89 「可選」 (繁中).
    let phraseZh: String
    /// Display line with agency lead (繁中).
    let displayZh: String
    /// Display line with agency lead (EN).
    let displayEn: String

    func display(language: AppPreferencesStore.Language) -> String {
        language == .en ? displayEn : displayZh
    }
}

/// Day-keyed outcome for the optional micro-intent (NS-112).
enum MorningMicroIntentOutcome: String, Equatable, Sendable {
    /// Not yet chosen or skipped.
    case pending
    /// User tapped the single intent chip (acknowledgment only).
    case chosen
    /// User tapped 「略過」 or completed 「今日已讀」 without choosing.
    case skipped
}

/// Picks at most one soft action from the Daily agency pool (NS-89).
enum MorningMicroIntentPicker {
    /// Copy / UI fragments banned on the micro-intent surface (NS-112 / NS-51).
    static let bannedFragments: [String] = [
        "必須", "務必", "一定要",
        "大吉", "大凶", "兇", "厄運",
        "再不", "錯過就", "不看就",
        "streak", "連續回來", "斷簽", "破功",
        "XP", "經驗值", "打卡任務",
        "你做了嗎", "did you do it",
        "買開運", "改運商品",
    ]

    /// Deterministic first soft 「可選」 item; nil when the choose column is empty.
    static func resolve(from guidance: DailyGuidance) -> MorningMicroIntentCandidate? {
        let choose = DailyAgencyOptionMapper.items(from: guidance).choose
        guard let first = choose.first else { return nil }
        let phrase = sanitize(first.phraseZh)
        guard !phrase.isEmpty else { return nil }
        return MorningMicroIntentCandidate(
            id: first.id,
            phraseZh: phrase,
            displayZh: MorningMicroIntentCopy.leadZh + phrase,
            displayEn: MorningMicroIntentCopy.leadEn + phrase
        )
    }

    static func containsBannedFragment(_ text: String) -> Bool {
        bannedFragments.contains { text.localizedCaseInsensitiveContains($0) }
    }

    static func sanitize(_ text: String) -> String {
        var result = DailyAgencyOptionMapper.sanitize(text)
        for fragment in bannedFragments where result.localizedCaseInsensitiveContains(fragment) {
            result = result.replacingOccurrences(
                of: fragment,
                with: "",
                options: [.caseInsensitive, .diacriticInsensitive]
            )
        }
        return result
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Day-keyed UserDefaults store for morning micro-intent (NS-112).
///
/// Aligns with `MorningRitualStore` day keys. Selecting an intent is optional
/// acknowledgment only — no timer, streak, XP, or later guilt ping.
enum MorningMicroIntentStore {
    private static let outcomePrefix = "northstar.morningMicroIntent.outcome."
    private static let phrasePrefix = "northstar.morningMicroIntent.phrase."
    private static let shownAnalyticsPrefix = "northstar.morningMicroIntent.shownFired."
    private static let terminalAnalyticsPrefix = "northstar.morningMicroIntent.terminalFired."

    /// Analytics names (NS-50; outside `coreFunnel`).
    static let shownAnalyticsName = "morning_micro_intent_shown"
    static let chosenAnalyticsName = "morning_micro_intent_chosen"
    static let skippedAnalyticsName = "morning_micro_intent_skipped"

    /// Local day key — same format as NS-78 (`yyyy-MM-dd`).
    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        MorningRitualStore.dayKey(for: date, calendar: calendar)
    }

    /// Whether the unread skim should surface the micro-intent control.
    ///
    /// Hidden after ritual complete (NS-98 glance path), when no candidate, or
    /// after an explicit skip. A chosen chip may remain visible until complete.
    static func shouldPresent(
        ritualComplete: Bool,
        candidate: MorningMicroIntentCandidate?,
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        guard !ritualComplete else { return false }
        guard candidate != nil else { return false }
        return outcome(dayKey: dayKey, defaults: defaults) != .skipped
    }

    static func outcome(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> MorningMicroIntentOutcome {
        let raw = defaults.string(forKey: outcomePrefix + dayKey) ?? ""
        return MorningMicroIntentOutcome(rawValue: raw) ?? .pending
    }

    static func outcome(
        on date: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> MorningMicroIntentOutcome {
        outcome(dayKey: dayKey(for: date, calendar: calendar), defaults: defaults)
    }

    /// Persisted chosen phrase for glance (nil when skipped / pending).
    static func chosenPhrase(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> String? {
        guard outcome(dayKey: dayKey, defaults: defaults) == .chosen else { return nil }
        let raw = defaults.string(forKey: phrasePrefix + dayKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return raw.isEmpty ? nil : raw
    }

    /// Optional glance crumb after NS-98 complete when a line was picked.
    static func glanceLine(
        dayKey: String,
        language: AppPreferencesStore.Language,
        defaults: UserDefaults = .standard
    ) -> String? {
        guard let phrase = chosenPhrase(dayKey: dayKey, defaults: defaults) else {
            return nil
        }
        let prefix = MorningMicroIntentCopy.resolve(language: language).glancePrefix
        return prefix + phrase
    }

    /// Record chip selection (acknowledgment only). Idempotent per day.
    @discardableResult
    static func markChosen(
        phrase: String,
        on date: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Bool {
        let key = dayKey(for: date, calendar: calendar)
        let trimmed = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if outcome(dayKey: key, defaults: defaults) == .chosen {
            return true
        }
        defaults.set(MorningMicroIntentOutcome.chosen.rawValue, forKey: outcomePrefix + key)
        defaults.set(trimmed, forKey: phrasePrefix + key)
        return true
    }

    /// Explicit 「略過」 or implicit skip via 「今日已讀」 without a prior choice.
    @discardableResult
    static func markSkipped(
        on date: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Bool {
        let key = dayKey(for: date, calendar: calendar)
        switch outcome(dayKey: key, defaults: defaults) {
        case .chosen:
            // Already acknowledged — do not overwrite with skip.
            return false
        case .skipped:
            return true
        case .pending:
            defaults.set(MorningMicroIntentOutcome.skipped.rawValue, forKey: outcomePrefix + key)
            defaults.removeObject(forKey: phrasePrefix + key)
            return true
        }
    }

    /// Fire-once gate for `morning_micro_intent_shown`.
    static func shouldFireShownAnalytics(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        !defaults.bool(forKey: shownAnalyticsPrefix + dayKey)
    }

    static func markShownAnalyticsFired(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) {
        defaults.set(true, forKey: shownAnalyticsPrefix + dayKey)
    }

    /// Fire-once gate for chosen / skipped terminal events.
    static func shouldFireTerminalAnalytics(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        !defaults.bool(forKey: terminalAnalyticsPrefix + dayKey)
    }

    static func markTerminalAnalyticsFired(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) {
        defaults.set(true, forKey: terminalAnalyticsPrefix + dayKey)
    }
}
