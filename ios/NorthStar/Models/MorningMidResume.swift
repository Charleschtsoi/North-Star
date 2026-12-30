import Foundation

/// NS-155 — same-morning mid-ritual resume (「接著剛才」) after a life interrupt.
///
/// Persists per local day-key so an expanded / scrolled Stage B (or unfinished
/// Stage A) can quietly restore without replaying NS-141 ink settle or guilt copy.
/// Completed days defer to NS-98 glance — the resume chip never appears then.
enum MorningMidResume {
    /// Ritual depth for the local calendar day.
    enum Phase: String, Equatable, Sendable {
        case stageA = "stage_a"
        case stageB = "stage_b"
        case complete = "complete"
    }

    /// Day-scoped snapshot written on expand / background / complete.
    struct Snapshot: Equatable, Sendable {
        var phase: Phase
        /// Optional ScrollView content offset (points); nil → Stage B top.
        var scrollY: Double?
        var updatedAt: TimeInterval
    }

    /// Decision for Daily `onAppear` / day-rollover rebind.
    enum AppearDecision: Equatable, Sendable {
        /// NS-78 / NS-154 complete — NS-98 owns chrome; no resume chip.
        case completed
        /// Mid-ritual Stage B — restore depth (+ scroll); soft chip once.
        case resumeStageB(scrollY: Double?)
        /// Mid-ritual Stage A only — stay Stage A; no false abandoned-depth copy.
        case resumeStageA
        /// First unread morning open — NS-141 settle path.
        case firstStageA
        /// Staging off / outside window / no mid-ritual latch → full layout.
        case fullLayout
    }

    private static let phasePrefix = "northstar.morningMidResume.phase."
    private static let scrollPrefix = "northstar.morningMidResume.scrollY."
    private static let updatedPrefix = "northstar.morningMidResume.updatedAt."
    /// Session latch: chip already dismissed for this day (auto-fade or tap).
    private static let chipDismissedPrefix = "northstar.morningMidResume.chipDismissed."

    /// Soft chip auto-fade ceiling (seconds).
    static let chipAutoFadeSeconds: TimeInterval = 4.0

    /// Analytics — mid-ritual Stage B resume painted (NS-50 companion).
    static let resumeEvent = "morning_mid_resume"
    /// Analytics — chip dismissed (tap or auto-fade).
    static let dismissEvent = "morning_mid_resume_dismiss"

    /// Forbidden guilt / incomplete-day / streak freeze framing.
    static let bannedCopyFragments: [String] = [
        "你中斷了",
        "未完成運勢",
        "回來補課",
        "你還沒看完",
        "斷了連續",
        "運勢未解鎖",
        "streak freeze",
        "streak",
        "連續回來",
        "斷簽",
        "破功",
        "FOMO",
        "大凶",
        "必做",
    ]

    // MARK: - Copy

    enum Copy {
        /// Soft resume chip (繁體中文).
        static let chipZh = "接著剛才"
        /// Soft resume chip (English).
        static let chipEn = "Continue from earlier"
        /// Accessibility hint — dismissible, no guilt.
        static let chipHintZh = "輕觸關閉。從你離開的地方繼續。"
        static let chipHintEn = "Tap to dismiss. Continue where you left off."

        static func chip(language: AppPreferencesStore.Language) -> String {
            language == .en ? chipEn : chipZh
        }

        static func chipHint(language: AppPreferencesStore.Language) -> String {
            language == .en ? chipHintEn : chipHintZh
        }
    }

    // MARK: - Persistence

    /// Load snapshot for `dayKey` when a phase was previously written.
    static func load(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Snapshot? {
        guard let raw = defaults.string(forKey: phasePrefix + dayKey),
              let phase = Phase(rawValue: raw)
        else { return nil }
        let scrollKey = scrollPrefix + dayKey
        let scrollY: Double? = defaults.object(forKey: scrollKey) == nil
            ? nil
            : defaults.double(forKey: scrollKey)
        let updated = defaults.double(forKey: updatedPrefix + dayKey)
        return Snapshot(
            phase: phase,
            scrollY: scrollY,
            updatedAt: updated > 0 ? updated : Date().timeIntervalSince1970
        )
    }

    /// Persist phase (+ optional scroll) for the local day. Idempotent overwrite.
    static func save(
        dayKey: String,
        phase: Phase,
        scrollY: Double? = nil,
        at date: Date = .now,
        defaults: UserDefaults = .standard
    ) {
        defaults.set(phase.rawValue, forKey: phasePrefix + dayKey)
        defaults.set(date.timeIntervalSince1970, forKey: updatedPrefix + dayKey)
        let scrollKey = scrollPrefix + dayKey
        if let scrollY {
            defaults.set(scrollY, forKey: scrollKey)
        }
        // Completing clears chip dismiss latch for cleanliness on next day keys only;
        // same-day complete never shows the chip anyway.
        if phase == .complete {
            defaults.removeObject(forKey: chipDismissedPrefix + dayKey)
        }
    }

    /// Update scroll offset without changing phase (background / scroll persist).
    static func updateScrollY(
        dayKey: String,
        scrollY: Double,
        at date: Date = .now,
        defaults: UserDefaults = .standard
    ) {
        guard load(dayKey: dayKey, defaults: defaults) != nil else { return }
        defaults.set(scrollY, forKey: scrollPrefix + dayKey)
        defaults.set(date.timeIntervalSince1970, forKey: updatedPrefix + dayKey)
    }

    /// Day rollover / freshness — drop resume state for a prior day key.
    static func clear(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) {
        defaults.removeObject(forKey: phasePrefix + dayKey)
        defaults.removeObject(forKey: scrollPrefix + dayKey)
        defaults.removeObject(forKey: updatedPrefix + dayKey)
        defaults.removeObject(forKey: chipDismissedPrefix + dayKey)
    }

    /// Whether the soft chip was already dismissed for this day (session latch).
    static func didDismissChip(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.string(forKey: chipDismissedPrefix + dayKey) == dayKey
    }

    static func markChipDismissed(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) {
        defaults.set(dayKey, forKey: chipDismissedPrefix + dayKey)
    }

    // MARK: - Appear resolve

    /// Branch Daily appear: complete → NS-98; stage_b → restore; stage_a → Stage A; else first/full.
    static func resolveAppear(
        dayKey: String,
        ritualComplete: Bool,
        stagingEnabled: Bool,
        inMorningWindow: Bool,
        hasOpenedToday: Bool,
        defaults: UserDefaults = .standard
    ) -> AppearDecision {
        if ritualComplete {
            // Align stored phase with complete when NS-78/154 won elsewhere.
            if load(dayKey: dayKey, defaults: defaults)?.phase != .complete {
                save(dayKey: dayKey, phase: .complete, defaults: defaults)
            }
            return .completed
        }

        if let snap = load(dayKey: dayKey, defaults: defaults) {
            switch snap.phase {
            case .complete:
                return .completed
            case .stageB:
                return .resumeStageB(scrollY: snap.scrollY)
            case .stageA:
                // Only Stage A was seen — stay Stage A; no abandoned-depth chip.
                return .resumeStageA
            }
        }

        // First open path (NS-141): unread + toggle + window + not yet opened.
        if stagingEnabled, inMorningWindow, !hasOpenedToday {
            return .firstStageA
        }
        return .fullLayout
    }

    /// Soft chip only for Stage B mid-resume, unread, and not yet dismissed today.
    static func shouldShowResumeChip(
        decision: AppearDecision,
        ritualComplete: Bool,
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        guard !ritualComplete else { return false }
        guard case .resumeStageB = decision else { return false }
        return !didDismissChip(dayKey: dayKey, defaults: defaults)
    }

    /// Whether Stage A ink settle may run (first open only — never on mid-ritual resume).
    static func shouldPlayInkSettle(decision: AppearDecision) -> Bool {
        if case .firstStageA = decision { return true }
        return false
    }

    // MARK: - Ban check

    static func containsBannedCopy(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedCopyFragments.contains { frag in
            lower.contains(frag.lowercased())
        }
    }
}
