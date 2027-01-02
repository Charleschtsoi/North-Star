import Foundation

/// NS-158 — soft 「今日落實」 day-carry of one 「可選」 agency option.
///
/// Exactly one choose-column item per ritual day-key. Invitation practice —
/// never a checklist streak, never guilt if unused, never selectable from
/// 「緩一緩」. Local-only; free tier fully available (NS-116).
enum DailyCarry {
    /// Chosen agency item id (`choose-0` / `choose-1`).
    static let itemIdKey = "northstar.dailyCarry.yiItemId"
    /// Snapshot phrase for glance / mid-day crumb (survives focus-lens reorder).
    static let phraseKey = "northstar.dailyCarry.phrase"
    /// Local calendar day (`yyyy-MM-dd`) the carry belongs to (NS-113 / NS-128).
    static let dayKeyKey = "northstar.dailyCarry.dayKey"
    /// Day key already painted on NS-98 / mid-day glance (once per day).
    static let glanceShownDayKey = "northstar.dailyCarry.glanceShownDay"

    /// Analytics event names (mirrored on `AnalyticsEvent`; outside coreFunnel).
    enum AnalyticsName {
        static let set = "daily_carry_set"
        static let cleared = "daily_carry_cleared"
        static let glanceShown = "daily_carry_glance_shown"
    }

    /// Copy fragments banned on carry surfaces (obligation / casino / FOMO).
    static let bannedCopyFragments: [String] = [
        "記得完成",
        "錯過宜事",
        "打卡",
        "未完成",
        "斷了連續",
        "streak",
        "XP",
        "經驗值",
        "你沒有落實",
        "你沒落實",
        "補做宜事",
        "運勢未解鎖",
        "completion rate",
        "habit streak",
    ]

    // MARK: - Day keys

    /// Local day key — same format as NS-78 / NS-113 (`yyyy-MM-dd`).
    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        MorningRitualStore.dayKey(for: date, calendar: calendar)
    }

    // MARK: - Persistence

    /// Stored soft carry for a single day, or `nil` when unset / stale.
    struct Carry: Equatable, Sendable {
        let itemId: String
        let phraseZh: String
        let dayKey: String
    }

    /// Whether `itemId` is a selectable 「可選」 carry target (never 緩一緩).
    static func isSelectableCarryItemId(_ itemId: String) -> Bool {
        let trimmed = itemId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if trimmed.hasPrefix("ease-") { return false }
        return trimmed.hasPrefix("choose-")
    }

    /// Load carry if still valid for `today` (purges prior-day leftovers).
    static func load(
        today: String,
        defaults: UserDefaults = .standard
    ) -> Carry? {
        purgeIfRolledOver(today: today, defaults: defaults)
        guard let itemId = defaults.string(forKey: itemIdKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !itemId.isEmpty,
              isSelectableCarryItemId(itemId),
              let phrase = defaults.string(forKey: phraseKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !phrase.isEmpty,
              let day = defaults.string(forKey: dayKeyKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !day.isEmpty,
              day == today else {
            return nil
        }
        return Carry(itemId: itemId, phraseZh: phrase, dayKey: day)
    }

    /// Whether a carry is set for `today`.
    static func isSet(
        today: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        load(today: today, defaults: defaults) != nil
    }

    /// Current carry item id for chrome, or `nil`.
    static func carriedItemId(
        today: String,
        defaults: UserDefaults = .standard
    ) -> String? {
        load(today: today, defaults: defaults)?.itemId
    }

    /// Current carry phrase for glance / mid-day, or `nil`.
    static func carriedPhrase(
        today: String,
        defaults: UserDefaults = .standard
    ) -> String? {
        load(today: today, defaults: defaults)?.phraseZh
    }

    /// Set soft day-carry. Cap = 1 per ritual day — overwrites any prior same-day pick.
    /// Rejects 緩一緩 / empty ids; returns `nil` when rejected (prior carry unchanged
    /// only when input is empty dayKey; otherwise clears on empty phrase).
    @discardableResult
    static func set(
        itemId: String,
        phraseZh: String,
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Carry? {
        let id = itemId.trimmingCharacters(in: .whitespacesAndNewlines)
        let phrase = phraseZh.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !dayKey.isEmpty else { return nil }
        guard isSelectableCarryItemId(id), !phrase.isEmpty else {
            // Invalid selection never becomes a carry (緩一緩 rejected).
            return nil
        }
        defaults.set(id, forKey: itemIdKey)
        defaults.set(phrase, forKey: phraseKey)
        defaults.set(dayKey, forKey: dayKeyKey)
        // Fresh pick resets glance latch so mid-day / reopen can show once again.
        if defaults.string(forKey: glanceShownDayKey) == dayKey {
            defaults.removeObject(forKey: glanceShownDayKey)
        }
        return Carry(itemId: id, phraseZh: phrase, dayKey: dayKey)
    }

    /// Set from a mapped agency item — only `.choose` rows are accepted.
    @discardableResult
    static func set(
        item: DailyAgencyOptionItem,
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Carry? {
        guard item.column == .choose else { return nil }
        return set(
            itemId: item.id,
            phraseZh: item.phraseZh,
            dayKey: dayKey,
            defaults: defaults
        )
    }

    /// Clear carry — 「先不帶」; no confirmation guilt sheet.
    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: itemIdKey)
        defaults.removeObject(forKey: phraseKey)
        defaults.removeObject(forKey: dayKeyKey)
        defaults.removeObject(forKey: glanceShownDayKey)
    }

    /// Drop stale carries whose day has rolled past `today`.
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

    // MARK: - Glance (NS-98 / mid-day)

    /// Whether glance may paint the carry crumb (once per day).
    static func shouldShowGlance(
        today: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        guard carriedPhrase(today: today, defaults: defaults) != nil else { return false }
        return defaults.string(forKey: glanceShownDayKey) != today
    }

    /// Mark first glance impression of today’s carry.
    static func markGlanceShown(
        today: String,
        defaults: UserDefaults = .standard
    ) {
        guard carriedPhrase(today: today, defaults: defaults) != nil else { return }
        defaults.set(today, forKey: glanceShownDayKey)
    }

    // MARK: - Copy

    enum Copy {
        static let applyZh = "落實"
        static let applyEn = "Carry"
        static let appliedZh = "今日落實"
        static let appliedEn = "Today’s carry"
        static let inviteZh = "今天可以試試"
        static let inviteEn = "You could try this today"
        static let clearZh = "先不帶"
        static let clearEn = "Not now"
        static let glanceLabelZh = "今日落實"
        static let glanceLabelEn = "Today’s carry"
        static let a11yApplyHintZh = "把這項可選設為今日落實"
        static let a11yApplyHintEn = "Set this option as today’s soft carry"
        static let a11yClearHintZh = "先不帶今日落實"
        static let a11yClearHintEn = "Clear today’s soft carry"
    }

    static func applyLabel(language: AppPreferencesStore.Language) -> String {
        language == .en ? Copy.applyEn : Copy.applyZh
    }

    static func appliedLabel(language: AppPreferencesStore.Language) -> String {
        language == .en ? Copy.appliedEn : Copy.appliedZh
    }

    static func inviteLabel(language: AppPreferencesStore.Language) -> String {
        language == .en ? Copy.inviteEn : Copy.inviteZh
    }

    static func clearLabel(language: AppPreferencesStore.Language) -> String {
        language == .en ? Copy.clearEn : Copy.clearZh
    }

    static func glanceLabel(language: AppPreferencesStore.Language) -> String {
        language == .en ? Copy.glanceLabelEn : Copy.glanceLabelZh
    }

    // MARK: - Analytics privacy

    /// Props — item id + day only; never raw phrase / PII / completion streak.
    static func analyticsProps(
        itemId: String?,
        dayKey: String,
        surface: String,
        extra: [String: String] = [:]
    ) -> [String: String] {
        var props: [String: String] = [
            "surface": surface,
            "day_key": dayKey,
        ]
        if let itemId, !itemId.isEmpty {
            props["item_id"] = itemId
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
