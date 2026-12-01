import Foundation

/// NS-126 — optional real-world morning cue stack 「接在…之後」.
///
/// Habit-anchor invitation only: attaches Home’s NS-60 ritual to an existing
/// life cue (coffee, water, commute). Never schedules pushes, never streaks,
/// never mid-onboarding. Default is unset — Home looks unchanged until chosen.
enum MorningStackCuePreset: String, CaseIterable, Identifiable, Sendable {
    case afterWater = "喝完水"
    case afterCoffee = "咖啡"
    case beforeLeave = "出門"
    case afterGrooming = "梳洗"

    var id: String { rawValue }

    /// Chip label shown in Settings / soft sheet (繁中).
    var chipLabelZh: String {
        switch self {
        case .afterWater: return "喝完水後"
        case .afterCoffee: return "咖啡後"
        case .beforeLeave: return "出門前"
        case .afterGrooming: return "梳洗後"
        }
    }

    /// Chip label (English secondary).
    var chipLabelEn: String {
        switch self {
        case .afterWater: return "After water"
        case .afterCoffee: return "After coffee"
        case .beforeLeave: return "Before leaving"
        case .afterGrooming: return "After getting ready"
        }
    }

    /// Stem stored in `morning_stack_cue` and composed into 「接在{cue}之後」.
    var stem: String { rawValue }

    static func matching(stem: String) -> MorningStackCuePreset? {
        allCases.first { $0.stem == stem }
    }
}

/// Persistence + copy helpers for the optional morning cue (NS-126).
enum MorningStackCue {
    /// Suggested approach key — local profile/settings only (no APNs coupling).
    static let storageKey = "morning_stack_cue"
    /// Lifetime flag: at least one NS-78 「今日已讀」 succeeded.
    static let everCompletedKey = "northstar.morningStack.everCompleted"
    /// Soft sheet presented at least once.
    static let offerShownKey = "northstar.morningStack.offerShown"
    /// User chose 「先不用」 — seals automatic soft path.
    static let offerDismissedKey = "northstar.morningStack.offerDismissed"

    /// Free-text cue max grapheme length (AC).
    static let maxFreeTextLength = 12

    /// Analytics event names (mirrored on `AnalyticsEvent`).
    enum AnalyticsName {
        static let set = "morning_cue_set"
        static let cleared = "morning_cue_cleared"
        static let homeTap = "morning_cue_home_tap"
    }

    /// Copy fragments banned on cue surfaces (guilt / streak / obedience).
    static let bannedCopyFragments: [String] = [
        "你必須", "別忘了連續", "連續回來", "斷簽", "破功",
        "streak", "必須", "錯過", "欠了", "FOMO",
    ]

    // MARK: - Persistence

    /// Current cue stem, or `nil` when unset.
    static func load(defaults: UserDefaults = .standard) -> String? {
        guard let raw = defaults.string(forKey: storageKey)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            return nil
        }
        return raw
    }

    /// Whether a cue is currently set.
    static func isSet(defaults: UserDefaults = .standard) -> Bool {
        load(defaults: defaults) != nil
    }

    /// Persist a normalized cue stem. Returns the stored value, or `nil` if cleared/invalid.
    @discardableResult
    static func set(
        _ raw: String?,
        defaults: UserDefaults = .standard
    ) -> String? {
        guard let normalized = normalize(raw) else {
            clear(defaults: defaults)
            return nil
        }
        defaults.set(normalized, forKey: storageKey)
        return normalized
    }

    /// Set from a preset chip.
    @discardableResult
    static func setPreset(
        _ preset: MorningStackCuePreset,
        defaults: UserDefaults = .standard
    ) -> String {
        defaults.set(preset.stem, forKey: storageKey)
        return preset.stem
    }

    /// Clear cue — Home line disappears immediately.
    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }

    /// Trim + grapheme-cap free text; empty → nil.
    static func normalize(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let capped = String(trimmed.prefix(maxFreeTextLength))
        return capped.isEmpty ? nil : capped
    }

    // MARK: - Soft offer gate

    static func hasEverCompleted(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: everCompletedKey)
    }

    /// Record that NS-78 completed at least once (lifetime).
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

    /// 「先不用」 — seals automatic soft path (Settings still editable).
    static func dismissOffer(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: offerDismissedKey)
        defaults.set(true, forKey: offerShownKey)
    }

    /// Whether the one-time soft sheet may present.
    ///
    /// Requires ≥1 successful morning complete, cue unset, and offer not yet
    /// sealed. Never mid-onboarding (caller must gate).
    static func shouldOffer(
        everCompleted: Bool,
        cueSet: Bool,
        offerDismissed: Bool,
        offerShown: Bool
    ) -> Bool {
        guard everCompleted else { return false }
        guard !cueSet else { return false }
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
            cueSet: isSet(defaults: defaults),
            offerDismissed: hasDismissedOffer(defaults: defaults),
            offerShown: hasShownOffer(defaults: defaults)
        )
    }

    // MARK: - Home copy

    /// Soft secondary line under NS-60 CTA when cue is set. `nil` when unset (no placeholder).
    static func homeLineZh(cue: String) -> String {
        "接在\(cue)之後 · 今日指引"
    }

    static func homeLineEn(cue: String) -> String {
        "After \(cue) · today's guidance"
    }

    static func homeLine(
        cue: String?,
        language: AppPreferencesStore.Language = .zhHant
    ) -> String? {
        guard let cue, !cue.isEmpty else { return nil }
        switch language {
        case .en: return homeLineEn(cue: cue)
        case .zhHant: return homeLineZh(cue: cue)
        }
    }

    // MARK: - Soft sheet / Settings copy

    enum Copy {
        static let settingsTitleZh = "晨間儀式"
        static let settingsTitleEn = "Morning ritual"
        static let settingsSubtitleZh = "可選：把今日指引接在你已有的習慣之後"
        static let settingsSubtitleEn = "Optional: stack today's guidance after a habit you already have"
        static let clearZh = "清除提示"
        static let clearEn = "Clear cue"
        static let unsetHintZh = "尚未設定 — 首頁維持原樣"
        static let unsetHintEn = "Unset — Home stays as it is"
        static let sheetHeadlineZh = "接在哪個之後？"
        static let sheetHeadlineEn = "Stack after which cue?"
        static let sheetBodyZh = "選一個你本來就會做的小事。北辰只是輕輕接在後面——沒有推播、沒有連續壓力。"
        static let sheetBodyEn = "Pick something you already do. 北辰 softly rides after it — no extra push, no streak pressure."
        static let sheetDismissZh = "先不用"
        static let sheetDismissEn = "Not now"
        static let freeTextPlaceholderZh = "自訂（最多 12 字）"
        static let freeTextPlaceholderEn = "Custom (max 12 chars)"
        static let saveZh = "就這個"
        static let saveEn = "Use this"
    }

    // MARK: - Analytics privacy

    /// Props for set/clear/home_tap — never raw free-text (hash or length bucket only).
    static func analyticsProps(
        cue: String?,
        surface: String
    ) -> [String: String] {
        var props: [String: String] = ["surface": surface]
        guard let cue, !cue.isEmpty else {
            props["state"] = "cleared"
            return props
        }
        if let preset = MorningStackCuePreset.matching(stem: cue) {
            props["source"] = "preset"
            props["preset"] = preset.rawValue
        } else {
            props["source"] = "custom"
            props["cue_len"] = String(cue.count)
            props["cue_hash"] = shortHash(cue)
        }
        props["state"] = "set"
        return props
    }

    /// Short non-reversible fingerprint for custom cues (no PII in cleartext).
    static func shortHash(_ text: String) -> String {
        // FNV-1a 32-bit — stable, no CryptoKit dependency in the host target.
        var hash: UInt32 = 2_166_136_261
        for byte in text.utf8 {
            hash ^= UInt32(byte)
            hash = hash &* 16_777_619
        }
        return String(format: "%08x", hash)
    }
}
