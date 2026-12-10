import Foundation

/// Explore 「溫故」 soft resurfacing when a learned term reappears (NS-135).
///
/// Literacy compounds into recognition: when Daily (or a 命盤 highlight) lights up a
/// term the user already finished via NS-68 / NS-95 / NS-134 / NS-107, surface at most
/// one calm day-bound 「溫故 · 你學過」 chip — never a homework stack, quiz, or push.
enum WenGuResurface {
    /// Analytics — chip/card painted (outside `coreFunnel`; distinct from NS-64 / NS-121).
    static let shownEvent = "wengu_shown"
    /// Analytics — user opened the finite refresh sheet.
    static let openEvent = "wengu_open"
    /// Analytics — user returned to Daily from the sheet.
    static let returnDailyEvent = "wengu_return_daily"

    /// Soft 白話 refresh budget — ≤60 words (CJK characters count as one word).
    static let maxPlainWords = 60

    /// Forbidden guilt / quiz / streak / homework fragments.
    static let bannedFragments: [String] = [
        "你忘了",
        "忘記了",
        "you forgot",
        "forgot",
        "quiz",
        "測驗",
        "答錯",
        "fail",
        "streak",
        "連續天數",
        "別斷簽",
        "作業",
        "homework",
        "XP",
        "趕緊複習",
        "再不看會",
        "錯過就",
        "大凶",
        "保證發財",
        "開運商品",
    ]

    /// Soft chrome copy (繁中 primary / EN secondary).
    enum SoftCopy {
        static let chipZh = "溫故 · 你學過"
        static let chipEn = "You know this"
        static let sheetTitleZh = "溫故"
        static let sheetTitleEn = "A gentle refresh"
        static let returnZh = "先回到今日"
        static let returnEn = "Back to today"
        static let termsAgainZh = "再看術語"
        static let termsAgainEn = "See the terms again"
        static let muteZh = "先不用提醒"
        static let muteEn = "Don't remind me"
        static let recognitionNoteZh = "這是你學過的——輕輕認一次就好。"
        static let recognitionNoteEn = "You've met this before — a soft nod is enough."
    }

    // MARK: - Candidate

    /// One day-bound 溫故 surface (at most one painted per day).
    struct Candidate: Equatable, Sendable, Identifiable {
        /// Stable NS-47 glossary / term id.
        let termId: String
        /// Display label (e.g. 廉貞、化忌).
        let displayZh: String
        let displayEn: String?
        /// 白話 refresh ≤ ``maxPlainWords``.
        let plainZh: String
        let plainEn: String?
        /// Optional explore module for 「再看術語」 / path fallback.
        let exploreModuleId: String?

        var id: String { termId }

        func display(language: AppPreferencesStore.Language) -> String {
            if language == .en, let displayEn, !displayEn.isEmpty { return displayEn }
            return displayZh
        }

        func plain(language: AppPreferencesStore.Language) -> String {
            if language == .en, let plainEn, !plainEn.isEmpty { return plainEn }
            return plainZh
        }
    }

    // MARK: - Word helpers (align with NS-134)

    /// CJK runs count per character; Latin runs by whitespace tokens.
    static func wordCount(_ text: String) -> Int {
        ProgressiveExplain.wordCount(text)
    }

    static func clipPlain(_ text: String, maxWords: Int = maxPlainWords) -> String {
        ProgressiveExplain.clipPlain(text, maxWords: maxWords)
    }

    static func containsBannedFragment(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedFragments.contains { lower.contains($0.lowercased()) }
    }

    static func sanitize(_ text: String) -> String {
        var out = text
        for ban in bannedFragments {
            out = out.replacingOccurrences(of: ban, with: "", options: .caseInsensitive)
        }
        return out
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Learned term store

/// Small on-device `learned_term_ids` set (NS-135). Sync with account later.
enum LearnedTermStore {
    static let idsKey = "northstar.learnedTerm.ids"
    static let mutedKey = "northstar.learnedTerm.muted"

    /// Mark a term learned after NS-68 complete, NS-95 explain, NS-134 expand, or NS-107 locate.
    static func markLearned(_ termId: String, defaults: UserDefaults = .standard) {
        let key = normalized(termId)
        guard !key.isEmpty else { return }
        var ids = learnedIds(defaults: defaults)
        guard !ids.contains(key) else { return }
        ids.insert(key)
        defaults.set(Array(ids).sorted(), forKey: idsKey)
    }

    static func learnedIds(defaults: UserDefaults = .standard) -> Set<String> {
        Set((defaults.stringArray(forKey: idsKey) ?? []).map(normalized).filter { !$0.isEmpty })
    }

    static func isLearned(_ termId: String, defaults: UserDefaults = .standard) -> Bool {
        learnedIds(defaults: defaults).contains(normalized(termId))
    }

    /// 「先不用提醒」 — suppress resurfacing for this term (agency, not guilt).
    static func mute(_ termId: String, defaults: UserDefaults = .standard) {
        let key = normalized(termId)
        guard !key.isEmpty else { return }
        var muted = mutedIds(defaults: defaults)
        muted.insert(key)
        defaults.set(Array(muted).sorted(), forKey: mutedKey)
    }

    static func mutedIds(defaults: UserDefaults = .standard) -> Set<String> {
        Set((defaults.stringArray(forKey: mutedKey) ?? []).map(normalized).filter { !$0.isEmpty })
    }

    static func isMuted(_ termId: String, defaults: UserDefaults = .standard) -> Bool {
        mutedIds(defaults: defaults).contains(normalized(termId))
    }

    static func reset(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: idsKey)
        defaults.removeObject(forKey: mutedKey)
    }

    static func normalized(_ termId: String) -> String {
        termId.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Map NS-107 locate `targetKey` (+ module glossary) onto a stable term id.
    static func termIdForLocate(
        targetKey: String,
        moduleGlossaryKey: String
    ) -> String {
        switch targetKey {
        case "ming_gong":
            return "ziwei.palace.命宮"
        case "ming_gong_star":
            return moduleGlossaryKey.isEmpty ? "ziwei.fourteen_stars" : moduleGlossaryKey
        case "day_master", "日主":
            return "bazi.day_master"
        case "sihua":
            return "ziwei.sihua"
        default:
            return moduleGlossaryKey.isEmpty ? targetKey : moduleGlossaryKey
        }
    }
}

// MARK: - Day-bound surface caps

/// ≤1 溫故 surface/day; suppress if that term was already opened today (NS-135).
enum WenGuResurfaceStore {
    /// Format: `yyyy-MM-dd|termId` — the single committed surface for the day.
    static let surfacedTokenKey = "northstar.wengu.surfacedToken"
    /// Format: `yyyy-MM-dd|termId` — term opened in the finite sheet today.
    static let openedTodayKey = "northstar.wengu.openedToday"
    static let shownAnalyticsDayKey = "northstar.wengu.shownAnalyticsDay"

    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
    }

    static func surfacedToken(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: surfacedTokenKey)
    }

    static func markSurfaced(dayKey: String, termId: String, defaults: UserDefaults = .standard) {
        defaults.set(
            "\(dayKey)|\(LearnedTermStore.normalized(termId))",
            forKey: surfacedTokenKey
        )
    }

    static func surfacedTermId(dayKey: String, defaults: UserDefaults = .standard) -> String? {
        guard let token = surfacedToken(defaults: defaults),
              token.hasPrefix("\(dayKey)|")
        else { return nil }
        return String(token.dropFirst(dayKey.count + 1))
    }

    static func openedToken(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: openedTodayKey)
    }

    static func markOpened(dayKey: String, termId: String, defaults: UserDefaults = .standard) {
        defaults.set("\(dayKey)|\(LearnedTermStore.normalized(termId))", forKey: openedTodayKey)
    }

    static func didOpenTermToday(
        dayKey: String,
        termId: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        openedToken(defaults: defaults) == "\(dayKey)|\(LearnedTermStore.normalized(termId))"
    }

    /// Whether any 溫故 open already happened today (blocks another surface).
    static func didOpenAnyToday(dayKey: String, defaults: UserDefaults = .standard) -> Bool {
        guard let token = openedToken(defaults: defaults) else { return false }
        return token.hasPrefix("\(dayKey)|")
    }

    static func shouldFireShownAnalytics(dayKey: String, defaults: UserDefaults = .standard) -> Bool {
        defaults.string(forKey: shownAnalyticsDayKey) != dayKey
    }

    static func markShownAnalytics(dayKey: String, defaults: UserDefaults = .standard) {
        defaults.set(dayKey, forKey: shownAnalyticsDayKey)
    }

    static func reset(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: surfacedTokenKey)
        defaults.removeObject(forKey: openedTodayKey)
        defaults.removeObject(forKey: shownAnalyticsDayKey)
    }
}

// MARK: - Resolver

/// Intersect today's insight term ids with ``LearnedTermStore`` under day caps.
enum WenGuResurfaceResolver {
    /// Build today's candidate term ids from Daily prose chips + optional lesson/chart keys.
    static func todayTermIds(
        guidance: DailyGuidance,
        extraTermIds: [String] = []
    ) -> [String] {
        var ordered: [String] = []
        var seen = Set<String>()
        let chips = DailyTermLibrary.chips(in: guidance)
        for chip in chips {
            let key = LearnedTermStore.normalized(chip.glossaryKey)
            guard !key.isEmpty, !seen.contains(key) else { continue }
            seen.insert(key)
            ordered.append(key)
        }
        for raw in extraTermIds {
            let key = LearnedTermStore.normalized(raw)
            guard !key.isEmpty, !seen.contains(key) else { continue }
            seen.insert(key)
            ordered.append(key)
        }
        return ordered
    }

    /// Resolve at most one day-bound candidate — or `nil` when no intersection / capped.
    static func resolve(
        todayTermIds: [String],
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> WenGuResurface.Candidate? {
        // After open today → hide; never stack a second term.
        if WenGuResurfaceStore.didOpenAnyToday(dayKey: dayKey, defaults: defaults) {
            return nil
        }

        // Re-paint the same committed chip for the rest of the day until open.
        if let existing = WenGuResurfaceStore.surfacedTermId(dayKey: dayKey, defaults: defaults) {
            if LearnedTermStore.isMuted(existing, defaults: defaults) { return nil }
            return makeCandidate(termId: existing)
        }

        let learned = LearnedTermStore.learnedIds(defaults: defaults)
        guard !learned.isEmpty else { return nil }

        let muted = LearnedTermStore.mutedIds(defaults: defaults)
        for termId in todayTermIds {
            guard learned.contains(termId) else { continue }
            guard !muted.contains(termId) else { continue }
            if let candidate = makeCandidate(termId: termId) {
                return candidate
            }
        }
        // No intersection — show nothing; never invent filler.
        return nil
    }

    /// Mark the chosen candidate as today's single surface (call when chip paints).
    static func commitSurface(
        _ candidate: WenGuResurface.Candidate,
        dayKey: String,
        defaults: UserDefaults = .standard
    ) {
        WenGuResurfaceStore.markSurfaced(
            dayKey: dayKey,
            termId: candidate.termId,
            defaults: defaults
        )
    }

    static func makeCandidate(termId: String) -> WenGuResurface.Candidate? {
        let catalog = ChartExploreCatalog.term(forKey: termId)
        let chip = DailyTermChip(glossaryKey: termId, display: catalog?.titleZh ?? shortLabel(termId))
        let explain = DailyTermLibrary.explain(for: chip)
        let plainZh = WenGuResurface.clipPlain(
            WenGuResurface.sanitize(explain.explainZh),
            maxWords: WenGuResurface.maxPlainWords
        )
        let plainEnRaw = explain.explainEn.map {
            WenGuResurface.clipPlain(
                WenGuResurface.sanitize($0),
                maxWords: WenGuResurface.maxPlainWords
            )
        }
        guard !plainZh.isEmpty else { return nil }
        guard !WenGuResurface.containsBannedFragment(plainZh) else { return nil }
        guard WenGuResurface.wordCount(plainZh) <= WenGuResurface.maxPlainWords else {
            return nil
        }
        return WenGuResurface.Candidate(
            termId: termId,
            displayZh: catalog?.titleZh ?? chip.display,
            displayEn: catalog?.titleEn,
            plainZh: plainZh,
            plainEn: (plainEnRaw?.isEmpty == false) ? plainEnRaw : nil,
            exploreModuleId: explain.exploreModuleId ?? catalog?.exploreModuleId
        )
    }

    private static func shortLabel(_ termId: String) -> String {
        if let last = termId.split(separator: ".").last, !last.isEmpty {
            return String(last)
        }
        return termId
    }
}
