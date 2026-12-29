import Foundation

/// NS-154 — Stage-A-sufficient 「今天先到這」 early close for low-capacity mornings.
///
/// One calm skim (identity + 「今日一句」) is enough to complete the morning ritual.
/// Uses the same `morning_ritual_complete` day-key as NS-78 — never a second flag.
/// Expanding Stage B later the same day keeps complete; no undo-done guilt.
enum MorningEarlyClose {
    /// Day key (`yyyy-MM-dd`) that used early close (for then-expand analytics).
    static let earlyCloseDayKey = "northstar.morningEarlyClose.day"
    /// Whether `morning_early_close_then_expand` already fired for that day.
    static let thenExpandFiredKey = "northstar.morningEarlyClose.thenExpandFired"

    /// Analytics — Stage A early close (NS-50 companion; outside `coreFunnel`).
    static let earlyCloseEvent = "morning_early_close"
    /// Analytics — expanded depth after early close same day.
    static let thenExpandEvent = "morning_early_close_then_expand"

    /// Forbidden guilt / unlock / streak framing on early-close surfaces.
    static let bannedCopyFragments: [String] = [
        "你還沒看完",
        "斷了連續",
        "運勢未解鎖",
        "解鎖更多命運",
        "unlock more fate",
        "streak",
        "連續回來",
        "斷簽",
        "破功",
        "大凶",
        "必做",
        "FOMO",
    ]

    // MARK: - Copy

    enum Copy {
        /// Primary Stage A early-close CTA (繁體中文).
        static let earlyCloseZh = "今天先到這"
        /// Primary Stage A early-close CTA (English).
        static let earlyCloseEn = "That's enough for today"
        /// Soft cluster hint when early close is primary (繁中) — same agency tone as NS-141.
        static let softHintZh = "先看一句就好。想看更多再展開。"
        /// Soft cluster hint (EN).
        static let softHintEn = "One line is enough. Expand when you want more."

        static func earlyCloseCTA(language: AppPreferencesStore.Language) -> String {
            language == .en ? earlyCloseEn : earlyCloseZh
        }

        static func softHint(language: AppPreferencesStore.Language) -> String {
            language == .en ? softHintEn : softHintZh
        }
    }

    // MARK: - Persistence

    /// Whether this local day completed via Stage A early close.
    static func didEarlyClose(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.string(forKey: earlyCloseDayKey) == dayKey
    }

    /// Persist early-close path for the local day (idempotent).
    static func markEarlyClose(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) {
        defaults.set(dayKey, forKey: earlyCloseDayKey)
    }

    /// Whether then-expand analytics may fire once for this day.
    static func shouldFireThenExpand(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        guard didEarlyClose(dayKey: dayKey, defaults: defaults) else { return false }
        return defaults.string(forKey: thenExpandFiredKey) != dayKey
    }

    /// Latch then-expand analytics for the day.
    static func markThenExpandFired(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) {
        defaults.set(dayKey, forKey: thenExpandFiredKey)
    }

    // MARK: - Ban check

    static func containsBannedCopy(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedCopyFragments.contains { frag in
            lower.contains(frag.lowercased())
        }
    }

    /// Stage A early close is offered only while staging is active and unread.
    ///
    /// When staging is OFF (full layout), NS-78 「今日已讀」 remains the single done
    /// control — early close collapses into that path.
    static func shouldOfferEarlyClose(
        stagingActive: Bool,
        stageBExpanded: Bool,
        ritualComplete: Bool
    ) -> Bool {
        stagingActive && !stageBExpanded && !ritualComplete
    }
}
