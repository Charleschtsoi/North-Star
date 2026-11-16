import Foundation

/// Evening wind-down reflection content (NS-66).
///
/// Opt-in bookend to the morning ritual: one reflective question plus one
/// sentence grounded in today's dual 八字×紫微 reading. Reflective, not predictive.
struct EveningWindDownContent: Equatable, Sendable, Identifiable {
    /// Stable day-bound id (`evening.{dayKey}`).
    let id: String
    /// ISO day key (`yyyy-MM-dd`).
    let dayKey: String
    /// Reflection prompt in 繁體中文.
    let questionZh: String
    /// Optional English prompt.
    let questionEn: String?
    /// One sentence tying to today's dual reading (繁中).
    let dualSentenceZh: String
    /// Optional English dual-reading sentence.
    let dualSentenceEn: String?

    func question(language: AppPreferencesStore.Language) -> String {
        if language == .en, let questionEn, !questionEn.isEmpty {
            return questionEn
        }
        return questionZh
    }

    func dualSentence(language: AppPreferencesStore.Language) -> String {
        if language == .en, let dualSentenceEn, !dualSentenceEn.isEmpty {
            return dualSentenceEn
        }
        return dualSentenceZh
    }
}

/// Localization keys for evening wind-down chrome (NS-66).
enum EveningWindDownKeys {
    static let title = "evening_wind_down.title"
    static let journalPlaceholder = "evening_wind_down.journal_placeholder"
    static let saveNote = "evening_wind_down.save_note"
    static let saved = "evening_wind_down.saved"
    static let privateNote = "evening_wind_down.private_note"
    static let windowHint = "evening_wind_down.window_hint"

    static let all: [String] = [
        title, journalPlaceholder, saveNote, saved, privateNote, windowHint,
    ]
}

/// Bilingual chrome for the evening reflection card (繁中 primary).
enum EveningWindDownL10n {
    private static let zhHant: [String: String] = [
        EveningWindDownKeys.title: "晚間收心",
        EveningWindDownKeys.journalPlaceholder: "寫下一句給今天的自己（僅存本機）",
        EveningWindDownKeys.saveNote: "保存私密筆記",
        EveningWindDownKeys.saved: "已保存",
        EveningWindDownKeys.privateNote: "僅存本機 · 預設不分享",
        EveningWindDownKeys.windowHint: "提醒時段",
    ]

    private static let en: [String: String] = [
        EveningWindDownKeys.title: "Evening wind-down",
        EveningWindDownKeys.journalPlaceholder: "One private note for today (on-device only)",
        EveningWindDownKeys.saveNote: "Save private note",
        EveningWindDownKeys.saved: "Saved",
        EveningWindDownKeys.privateNote: "On-device only · not shared by default",
        EveningWindDownKeys.windowHint: "Reminder window",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }
}

/// Curated evening prompts + dual-reading sentence builder (NS-66).
///
/// Templates stay agency-framed (NS-40): reflective, finite, no sleep-anxiety
/// or fear language.
enum EveningWindDownLibrary {
    /// Allowed evening hours for the user-chosen local notification window.
    static let allowedEveningHours: [Int] = [19, 20, 21]

    /// Default local hour when evening wind-down is opted in (NS-61 / NS-66).
    static let defaultEveningHour = 20

    private struct Prompt: Equatable {
        let questionZh: String
        let questionEn: String
    }

    /// Rotating reflection questions — calm close, not prediction.
    private static let prompts: [Prompt] = [
        .init(
            questionZh: "今天哪一件小事，值得你靜靜收下？",
            questionEn: "Which small moment today is worth quietly keeping?"
        ),
        .init(
            questionZh: "若只留一句話給今天的自己，會是什麼？",
            questionEn: "If you left one sentence for today’s self, what would it be?"
        ),
        .init(
            questionZh: "此刻你可以放下什麼，讓夜晚輕一點？",
            questionEn: "What can you set down now so the evening feels lighter?"
        ),
        .init(
            questionZh: "今天你有沒有對自己誠實一點？",
            questionEn: "Were you a little more honest with yourself today?"
        ),
        .init(
            questionZh: "哪一段節奏，明天可以更柔一點？",
            questionEn: "Which pace could be softer tomorrow?"
        ),
        .init(
            questionZh: "今天的選擇裡，哪一步是你主動的？",
            questionEn: "In today’s choices, which step was yours on purpose?"
        ),
        .init(
            questionZh: "若明天只帶一件提醒上路，你會選什麼？",
            questionEn: "If tomorrow carries only one reminder, what would you choose?"
        ),
    ]

    /// Fragments that must never appear in evening copy (sleep anxiety / fear).
    static let bannedFragments: [String] = [
        "失眠", "睡不好", "惡夢", "大凶", "大難", "會死", "病重",
        "錯過運勢", "來不及", "必須馬上", "nightmare", "can't sleep", "fatal",
    ]

    /// Build today's evening card from dual daily guidance.
    static func resolve(
        guidance: DailyGuidance,
        date: Date = .now,
        calendar: Calendar = .current
    ) -> EveningWindDownContent {
        let dayKey = Self.dayKey(for: date, calendar: calendar)
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        let prompt = prompts[dayOfYear % prompts.count]
        let dualZh = dualSentenceZh(from: guidance)
        let dualEn = dualSentenceEn(from: guidance, fallbackZh: dualZh)
        return EveningWindDownContent(
            id: "evening.\(dayKey)",
            dayKey: dayKey,
            questionZh: prompt.questionZh,
            questionEn: prompt.questionEn,
            dualSentenceZh: dualZh,
            dualSentenceEn: dualEn
        )
    }

    /// Whether a local evening notification may fire for this clock time.
    ///
    /// Requires opt-in, not muted, outside quiet hours, and inside the
    /// user-chosen evening hour window (hour match). NS-111 also blocks after
    /// 「今晚已收」 / 「今晚略過」 for the same local night.
    static func mayScheduleLocalNotification(
        date: Date = .now,
        calendar: Calendar = .current,
        eveningEnabled: Bool = PushCadenceSettings.eveningWindDownEnabled,
        eveningHour: Int = PushCadenceSettings.eveningHour,
        isMuted: Bool = PushCadenceSettings.isMuted,
        isPaused: Bool = GuidancePauseSettings.isPaused,
        defaults: UserDefaults = .standard
    ) -> Bool {
        guard eveningEnabled else { return false }
        guard !isMuted else { return false }
        // NS-70 — intentional Pause suppresses evening wind-down locals.
        guard !isPaused else { return false }
        // NS-111 — finite night: complete / skip suppress further evening nudges.
        guard EveningCompleteStore.mayDeliverEveningNudge(
            date: date,
            calendar: calendar,
            defaults: defaults,
            eveningEnabled: eveningEnabled,
            isPaused: isPaused
        ) else { return false }
        guard allowedEveningHours.contains(eveningHour) else { return false }
        if PushCadenceSettings.inQuietHours(date: date, calendar: calendar) {
            return false
        }
        let hour = calendar.component(.hour, from: date)
        return hour == eveningHour
    }

    /// True when copy contains banned sleep-anxiety / fear fragments.
    static func containsBannedLanguage(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return bannedFragments.contains { fragment in
            text.contains(fragment) || lowered.contains(fragment.lowercased())
        }
    }

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 0
        let m = comps.month ?? 0
        let d = comps.day ?? 0
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    // MARK: - Dual sentence

    private static func dualSentenceZh(from guidance: DailyGuidance) -> String {
        let headline = guidance.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        let focus = guidance.focus.trimmingCharacters(in: .whitespacesAndNewlines)
        let dm = guidance.dayMasterLabelZh?.trimmingCharacters(in: .whitespacesAndNewlines)
        let pillar = guidance.dayPillarLabel?.trimmingCharacters(in: .whitespacesAndNewlines)

        var parts: [String] = []
        if let dm, !dm.isEmpty, let pillar, !pillar.isEmpty {
            parts.append("今日\(dm)·流日\(pillar)")
        } else if let dm, !dm.isEmpty {
            parts.append("今日\(dm)")
        }
        if !headline.isEmpty {
            parts.append(headline)
        }
        if !focus.isEmpty {
            parts.append("焦點在「\(focus)」——收工時，輕輕放下即可。")
        } else {
            parts.append("把白天的力氣收一收，不必再多證明什麼。")
        }
        let joined = parts.joined(separator: "。").replacingOccurrences(of: "。。", with: "。")
        return sanitize(joined)
    }

    private static func dualSentenceEn(from guidance: DailyGuidance, fallbackZh: String) -> String {
        let headline = guidance.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        let focus = guidance.focus.trimmingCharacters(in: .whitespacesAndNewlines)
        if headline.isEmpty && focus.isEmpty {
            return "Close the day gently — today’s dual reading stays with you; no more proving needed."
        }
        if !focus.isEmpty {
            return "Today’s dual thread: \(headline.isEmpty ? fallbackZh : headline). Focus was “\(focus)” — set it down softly."
        }
        return "Today’s dual thread: \(headline). Rest without rewriting the day."
    }

    private static func sanitize(_ text: String) -> String {
        var result = text
        for fragment in bannedFragments where result.contains(fragment) {
            result = result.replacingOccurrences(of: fragment, with: "")
        }
        return result
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
