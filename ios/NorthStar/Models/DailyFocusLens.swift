import Foundation

/// Day-bound user focus lens 「今天我關心」 for Daily (NS-130).
///
/// Defaults to the NS-88 engine-chosen focus when untouched. A user override is
/// keyed to the same ritual local date as NS-113 / NS-128 (`YYYY-MM-DD`) so the
/// next day starts fresh — no sticky “wrong focus yesterday” guilt, streak, or XP.
enum DailyFocusLens {
    /// Analytics — picker painted (outside `coreFunnel`).
    static let shownEvent = "daily_focus_lens_shown"
    /// Analytics — user changed the day lens.
    static let changedEvent = "daily_focus_lens_changed"
    /// Analytics property key for the effective domain id.
    static let domainPropertyKey = "daily_focus_lens_domain"

    /// Soft copy / UI ban list (agency, never FOMO / paywall bait / streak).
    static let bannedFragments: [String] = [
        "再不看會", "不看就", "錯過就", "今天不看",
        "wrong focus", "wrong focus yesterday", "你忽略了",
        "streak", "連續回來", "斷簽", "破功",
        "XP", "經驗值", "打卡任務",
        "unlock", "升級才能", "訂閱才能", "paywall",
        "大吉", "大凶", "兇", "厄運", "失敗",
        "保證獲利", "必賺", "治病", "會死",
        "命運已定", "無解", "FOMO",
    ]

    /// Soft keyword tags for optional 宜忌 reorder (phrases lack structured tags).
    /// Spec 財運≈體力 / 健康≈心情 documented on `DailyWeatherScoreCopyBank`.
    static let softDomainKeywords: [String: [String]] = [
        "career": ["事業", "工作", "交付", "草稿", "定位", "表達", "工具", "會議"],
        "love": ["感情", "關係", "界線", "共識", "並肩", "詢問", "陪伴"],
        "energy": ["體力", "休息", "安頓", "回身", "修整", "留白", "冷卻", "財運"],
        "mood": ["心情", "自持", "消化", "轉譯", "節奏", "健康", "內在"],
    ]

    // MARK: - Soft copy

    enum SoftCopy {
        static let titleZh = "今天我關心"
        static let titleEn = "Today I care about"
        static let freeNoteZh = "免費可調 · 焦點可讀"
        static let freeNoteEn = "Free to choose · focus readable"
        static let engineDefaultHintZh = "今日焦點"
        static let engineDefaultHintEn = "Today’s focus"
    }

    // MARK: - Domains

    /// Shipped meter set (NS-88) — Spec §3.3 財運/健康 stay documented-only.
    static var domains: [(id: String, titleZh: String)] {
        DailyWeatherScoreCopyBank.domainOrder
    }

    static func isValidDomainID(_ id: String) -> Bool {
        domains.contains { $0.id == id }
    }

    static func titleZh(forDomainID id: String) -> String {
        domains.first { $0.id == id }?.titleZh ?? id
    }

    // MARK: - Resolve

    /// Effective focus domain — user override wins when valid; else engine focus.
    static func effectiveDomainID(
        engineFocusTag: String,
        categories: [DailyGuidance.Category],
        userOverrideID: String?
    ) -> String {
        if let override = userOverrideID?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !override.isEmpty,
           isValidDomainID(override) {
            return override
        }
        return DailyWeatherScoreMapper.focusDomainID(
            focusTag: engineFocusTag,
            categories: categories
        )
    }

    /// Convenience from guidance + optional override.
    static func effectiveDomainID(
        from guidance: DailyGuidance,
        userOverrideID: String?
    ) -> String {
        effectiveDomainID(
            engineFocusTag: guidance.focus,
            categories: guidance.categories,
            userOverrideID: userOverrideID
        )
    }

    /// Whether the effective lens differs from the engine default.
    static func isUserOverrideActive(
        from guidance: DailyGuidance,
        userOverrideID: String?
    ) -> Bool {
        guard let override = userOverrideID?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !override.isEmpty,
              isValidDomainID(override) else { return false }
        let engine = DailyWeatherScoreMapper.focusDomainID(
            focusTag: guidance.focus,
            categories: guidance.categories
        )
        return override != engine
    }

    /// Soft-match a phrase to a domain via keyword tags (optional 宜忌 reorder).
    static func softDomainID(forPhrase phrase: String) -> String? {
        let text = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        for (domainID, keywords) in softDomainKeywords {
            if keywords.contains(where: { text.contains($0) }) {
                return domainID
            }
        }
        return nil
    }

    static func containsBannedFragment(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedFragments.contains { frag in
            lower.contains(frag.lowercased())
        }
    }

    static func isCalmLabel(_ label: String) -> Bool {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        return !containsBannedFragment(trimmed)
    }
}

/// Day-keyed UserDefaults store for the Daily focus lens override (NS-130).
///
/// Nil override → engine default. Keys expire naturally by day suffix — a new
/// ritual date has no key, so the picker resets without guilt copy.
enum DailyFocusLensStore {
    private static let overridePrefix = "northstar.daily.focusLens."
    private static let shownAnalyticsPrefix = "northstar.daily.focusLens.shownFired."

    /// Persist / read using the NS-113 ritual day key (`YYYY-MM-DD`).
    static func overrideDomainID(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> String? {
        let raw = defaults.string(forKey: overridePrefix + dayKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !raw.isEmpty, DailyFocusLens.isValidDomainID(raw) else { return nil }
        return raw
    }

    /// Set or clear the day override. Passing the engine domain clears sticky state.
    static func setOverrideDomainID(
        _ domainID: String?,
        dayKey: String,
        engineDomainID: String,
        defaults: UserDefaults = .standard
    ) {
        let key = overridePrefix + dayKey
        guard let domainID else {
            defaults.removeObject(forKey: key)
            return
        }
        let trimmed = domainID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard DailyFocusLens.isValidDomainID(trimmed) else {
            defaults.removeObject(forKey: key)
            return
        }
        // Selecting the engine default clears the override so next paint is fresh.
        if trimmed == engineDomainID {
            defaults.removeObject(forKey: key)
            return
        }
        defaults.set(trimmed, forKey: key)
    }

    /// Fire `daily_focus_lens_shown` at most once per ritual day.
    static func shouldFireShownAnalytics(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        let key = shownAnalyticsPrefix + dayKey
        if defaults.bool(forKey: key) { return false }
        defaults.set(true, forKey: key)
        return true
    }

    /// Test helper — wipe day keys.
    static func resetForTesting(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) {
        defaults.removeObject(forKey: overridePrefix + dayKey)
        defaults.removeObject(forKey: shownAnalyticsPrefix + dayKey)
    }
}
