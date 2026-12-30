import Foundation

/// NS-141 — 「醒神漸顯」 half-awake staged first-open for unread Daily.
///
/// On first unread open inside the morning window, Daily paints Stage A
/// (identity + 「今日一句」 + soft CTAs) before scores / 宜忌 / dual peek /
/// micro-intent. Expansion is intentional — scroll past Stage A or tap
/// 「展開今日」 — never a game level or streak unlock.
///
/// NS-155 — mid-ritual same-day resume (phase / scroll / 「接著剛才」 chip)
/// lives in ``MorningMidResume``; this coordinator still owns first-open
/// gating, ink settle, and expand latches.
enum MorningRevealCoordinator {
    /// Settings toggle — default ON when key absent.
    static let enabledKey = "northstar.morningReveal.enabled"
    /// Local calendar day (`yyyy-MM-dd`) already opened on Daily (first-open gate).
    static let openedDayKey = "northstar.morningReveal.openedDay"
    /// Session/day latch that Stage B was already expanded (optional mirror).
    static let expandedDayKey = "northstar.morningReveal.expandedDay"

    /// Inclusive morning window start hour (local). Default 05:00.
    static let defaultWindowStartHour = 5
    /// Inclusive morning window last hour (local). Default 10 → through 10:59.
    static let defaultWindowEndHour = 10

    /// Optional ink settle ceiling (seconds). Reduce Motion → 0.
    static let inkSettleMaxSeconds: TimeInterval = 1.5

    /// Scroll threshold: expand when ≥ this fraction of Stage A has left the viewport.
    static let scrollExpandFraction: CGFloat = 0.5

    /// Analytics (NS-50 companions; outside `coreFunnel`).
    enum AnalyticsName {
        static let stagedOpen = "morning_staged_open"
        static let stageBExpand = "morning_stage_b_expand"
        static let stageBScroll = "morning_stage_b_scroll"
    }

    /// Copy / chrome fragments banned on staged surfaces.
    static let bannedCopyFragments: [String] = [
        "解鎖更多命運",
        "unlock more fate",
        "升級關卡",
        "level up",
        "streak",
        "連續回來",
        "斷簽",
        "game level",
        "破功",
        "FOMO",
        "大凶",
        "必做",
    ]

    // MARK: - Settings

    /// 「醒神漸顯」 preference — default ON.
    static func isEnabled(defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: enabledKey) == nil {
            return true
        }
        return defaults.bool(forKey: enabledKey)
    }

    /// Persist Settings → 晨間儀式 toggle.
    static func setEnabled(_ enabled: Bool, defaults: UserDefaults = .standard) {
        defaults.set(enabled, forKey: enabledKey)
    }

    // MARK: - Day keys

    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 0
        let m = comps.month ?? 0
        let d = comps.day ?? 0
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    /// Whether Daily has already opened for `dayKey` (first-open consumed).
    static func hasOpenedToday(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.string(forKey: openedDayKey) == dayKey
    }

    /// Mark today’s Daily open so staging cannot restart later the same day.
    static func markOpened(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) {
        defaults.set(dayKey, forKey: openedDayKey)
    }

    /// Whether Stage B was already expanded for `dayKey`.
    static func hasExpandedToday(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.string(forKey: expandedDayKey) == dayKey
    }

    /// Persist Stage B expand for the local day (survives brief backgrounding).
    static func markExpanded(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) {
        defaults.set(dayKey, forKey: expandedDayKey)
    }

    // MARK: - Window

    /// Local hour inside configurable morning window (default 05:00–10:59).
    static func isInMorningWindow(
        hour: Int,
        startHour: Int = defaultWindowStartHour,
        endHour: Int = defaultWindowEndHour
    ) -> Bool {
        hour >= startHour && hour <= endHour
    }

    static func localHour(for date: Date = .now, calendar: Calendar = .current) -> Int {
        calendar.component(.hour, from: date)
    }

    // MARK: - Gate

    /// Whether Stage A staging should apply for this Daily paint.
    ///
    /// Requires: toggle ON, unread ritual, first open of local day, morning window.
    /// Completed days never stage (NS-98 glance owns re-open).
    static func shouldStage(
        ritualComplete: Bool,
        enabled: Bool? = nil,
        hour: Int,
        dayKey: String,
        defaults: UserDefaults = .standard,
        startHour: Int = defaultWindowStartHour,
        endHour: Int = defaultWindowEndHour
    ) -> Bool {
        if ritualComplete { return false }
        let on = enabled ?? isEnabled(defaults: defaults)
        guard on else { return false }
        guard isInMorningWindow(hour: hour, startHour: startHour, endHour: endHour) else {
            return false
        }
        // First open only — once `openedDay` matches, later visits use full layout.
        guard !hasOpenedToday(dayKey: dayKey, defaults: defaults) else { return false }
        return true
    }

    /// Evaluate staging for a live appear, then consume the first-open latch.
    ///
    /// Call once per Daily appear with the *pre-mark* opened state. Returns whether
    /// this paint should begin in Stage A; always marks the day opened afterward.
    static func beginSession(
        ritualComplete: Bool,
        hour: Int,
        dayKey: String,
        defaults: UserDefaults = .standard,
        startHour: Int = defaultWindowStartHour,
        endHour: Int = defaultWindowEndHour
    ) -> Bool {
        let stage = shouldStage(
            ritualComplete: ritualComplete,
            hour: hour,
            dayKey: dayKey,
            defaults: defaults,
            startHour: startHour,
            endHour: endHour
        )
        markOpened(dayKey: dayKey, defaults: defaults)
        // Already expanded earlier today → start in Stage B even if gate somehow passes.
        if stage, hasExpandedToday(dayKey: dayKey, defaults: defaults) {
            return false
        }
        return stage
    }

    // MARK: - Ink settle

    /// Duration for optional ink settle; `0` when Reduce Motion is on.
    static func inkSettleDuration(reduceMotion: Bool) -> TimeInterval {
        reduceMotion ? 0 : inkSettleMaxSeconds
    }

    // MARK: - Scroll

    /// Whether scroll progress past Stage A should expand to Stage B.
    ///
    /// - Parameter scrolledAwayFraction: how much of Stage A height has left the
    ///   top of the viewport (`0` = fully visible, `1` = fully scrolled away).
    static func shouldExpandFromScroll(
        scrolledAwayFraction: CGFloat,
        threshold: CGFloat = scrollExpandFraction
    ) -> Bool {
        scrolledAwayFraction >= threshold
    }

    // MARK: - Ban check

    static func containsBannedCopy(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedCopyFragments.contains { frag in
            lower.contains(frag.lowercased())
        }
    }

    // MARK: - Copy

    enum Copy {
        static let expandZh = "展開今日"
        static let expandEn = "Expand today"
        /// NS-154 — Stage A primary early-close CTA (delegates to MorningEarlyClose).
        static let earlyCloseZh = MorningEarlyClose.Copy.earlyCloseZh
        static let earlyCloseEn = MorningEarlyClose.Copy.earlyCloseEn
        static let settingsToggleZh = "醒神漸顯"
        static let settingsToggleEn = "Gentle morning reveal"
        static let settingsHintZh = "早晨第一次打開時，先看一句再展開深度。"
        static let settingsHintEn = "On the first morning open, show one line before depth."
        static let softClusterHintZh = "先看一句就好。想看更多再展開。"
        static let softClusterHintEn = "One line is enough. Expand when you want more."

        static func expandCTA(language: AppPreferencesStore.Language) -> String {
            language == .en ? expandEn : expandZh
        }

        static func earlyCloseCTA(language: AppPreferencesStore.Language) -> String {
            MorningEarlyClose.Copy.earlyCloseCTA(language: language)
        }

        static func settingsToggle(language: AppPreferencesStore.Language) -> String {
            language == .en ? settingsToggleEn : settingsToggleZh
        }

        static func settingsHint(language: AppPreferencesStore.Language) -> String {
            language == .en ? settingsHintEn : settingsHintZh
        }

        static func softClusterHint(language: AppPreferencesStore.Language) -> String {
            language == .en ? softClusterHintEn : softClusterHintZh
        }
    }
}
