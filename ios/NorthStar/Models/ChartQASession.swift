import Foundation

/// Finite Explore 「問問你的盤」 session (NS-120).
///
/// Max 3 turns per entry point, then a calm close. Daily caps (free 1 /
/// premium 5) are enforced server-side; client mirrors offline + turn logic.
enum ChartQASession {
    /// Analytics — panel shown under lesson / chart explain / term chip.
    static let shownEvent = "chart_qa_shown"
    /// Analytics — user submitted a question (topic bucket only).
    static let askEvent = "chart_qa_ask"
    /// Analytics — answer rendered (online or offline).
    static let answerEvent = "chart_qa_answer"
    /// Analytics — session reached turn cap / calm close.
    static let doneEvent = "chart_qa_done"
    /// Analytics — daily quota exhausted soft notice.
    static let quotaEvent = "chart_qa_quota"

    static let maxTurnsPerEntry = 3
    static let maxWords = 120
    static let freeDailyLimit = 1
    static let premiumDailyLimit = 5

    static let placeholderZh = "這對我來說代表什麼？"
    static let placeholderEn = "What does this mean for me?"
    static let titleZh = "問問你的盤"
    static let titleEn = "Ask your chart"
    static let closeZh = "先消化一下，明天再來"
    static let closeEn = "Sit with this for now — come back tomorrow."
    static let insufficientZh = "目前資料不足，可以先看看相關的課"
    static let insufficientEn = "Not enough chart data yet — try a related Explore lesson first."
    static let sendZh = "送出"
    static let sendEn = "Send"
    static let offlineBadgeZh = "離線教育回應"
    static let offlineBadgeEn = "Offline educational reply"
    static let citationHeaderZh = "盤上依據"
    static let citationHeaderEn = "Chart citations"
    static let expandZh = "展開提問"
    static let expandEn = "Ask a follow-up"
    static let collapseZh = "收合"
    static let collapseEn = "Collapse"
    static let remainingFormatZh = "此處還可再問 %d 次"
    static let remainingFormatEn = "%d follow-ups left here"
    static let quotaExhaustedZh = "今日提問次數已用完，明天再來。"
    static let quotaExhaustedEn = "Today’s questions are used — come back tomorrow."

    /// Forbidden medical / legal / fear fragments (AC + NS-51).
    static let bannedFragments: [String] = [
        "癌症", "絕症", "會死", "保證發財", "必分手", "官司必贏",
        "治病", "必中大奖", "命運已定", "你會死", "terminal",
        "you will die", "guaranteed profit", "legal win",
    ]

    enum EntryKind: String, Sendable {
        case exploreLesson = "explore_lesson"
        case chartTap = "chart_tap"
        case termChip = "term_chip"
    }

    /// One rendered turn (user + assistant).
    struct Turn: Identifiable, Equatable, Sendable {
        let id: UUID
        let question: String
        let answer: String
        let citations: [ChartQACitationDTO]
        let topic: String
        let offline: Bool
        let turnIndex: Int

        init(
            id: UUID = UUID(),
            question: String,
            answer: String,
            citations: [ChartQACitationDTO],
            topic: String,
            offline: Bool,
            turnIndex: Int
        ) {
            self.id = id
            self.question = question
            self.answer = answer
            self.citations = citations
            self.topic = topic
            self.offline = offline
            self.turnIndex = turnIndex
        }
    }

    /// Soft topic buckets for CMS gap telemetry (no raw question stored).
    static func classifyTopic(question: String, contextKey: String? = nil) -> String {
        let blob = "\(question) \(contextKey ?? "")".lowercased()
        let pairs: [(String, [String])] = [
            ("career", ["事業", "工作", "官祿", "career", "job", "work"]),
            ("wealth", ["財", "錢", "wealth", "money", "財帛"]),
            ("relationship", ["感情", "夫妻", "愛情", "love", "partner", "關係"]),
            ("self", ["自己", "命宮", "性格", "日主", "self", "who am i"]),
            ("timing", ["大運", "流年", "時機", "timing", "when"]),
            ("star", ["星", "紫微", "天機", "武曲", "star", "palace", "宮"]),
        ]
        for (topic, needles) in pairs {
            if needles.contains(where: { blob.contains($0.lowercased()) }) {
                return topic
            }
        }
        return "general"
    }

    /// Mixed CJK/Latin word count matching backend budget.
    static func wordCount(_ text: String) -> Int {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }
        let latin = trimmed.ranges(of: "[A-Za-z0-9']+", options: .regularExpression).count
        let cjk = trimmed.unicodeScalars.filter { (0x4E00...0x9FFF).contains($0.value) }.count
        return latin + cjk
    }

    static func containsBannedFragment(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedFragments.contains { lower.contains($0.lowercased()) }
    }

    static func assertSafe(_ text: String) {
        assert(!containsBannedFragment(text), "NS-120 banned fragment in: \(text)")
    }

    /// Build request facts from dual identity + optional focus.
    static func facts(
        identity: DualIdentitySummary?,
        palaceFocus: String? = nil,
        starFocus: String? = nil,
        pillarsSummary: String? = nil,
        shishen: String? = nil
    ) -> ChartQAFactsDTO {
        ChartQAFactsDTO(
            dayMaster: identity?.dayMaster,
            pillarsSummary: pillarsSummary,
            shishen: shishen,
            mingGongStars: identity.map { DualIdentitySummary.mingLabel(from: $0.mingGongStars) },
            palaceFocus: palaceFocus,
            starFocus: starFocus,
            dualIdentity: identity?.summary
        )
    }

    /// Offline canned educational answer (AI / network unavailable).
    static func offlineAnswer(
        question: String,
        facts: ChartQAFactsDTO,
        entryId: String,
        turnIndex: Int,
        language: AppPreferencesStore.Language = .zhHant,
        contextKey: String? = nil
    ) -> ChartQAResponseDTO {
        let topic = classifyTopic(question: question, contextKey: contextKey)
        let citations = offlineCitations(from: facts)
        let grounded = facts.hasGrounding && !citations.isEmpty

        let answerZh: String
        let answerEn: String
        if !grounded {
            answerZh = insufficientZh
            answerEn = insufficientEn
        } else {
            let identity = facts.dualIdentity
                ?? [facts.dayMaster, facts.mingGongStars].compactMap { $0 }.joined(separator: " · ")
            var zh = "從你盤上的「\(identity)」看——"
            var en = "From your chart 「\(identity)」—"
            for cite in citations.prefix(3) {
                if cite.system == "bazi" {
                    zh += "八字座標是\(cite.label)「\(cite.value)」。"
                    en += " BaZi anchor: \(cite.label) 「\(cite.value)」."
                } else if cite.system == "ziwei" {
                    zh += "紫微標出\(cite.label)「\(cite.value)」。"
                    en += " Zi Wei marks \(cite.label) 「\(cite.value)」."
                } else {
                    zh += "雙盤身份「\(cite.value)」是這次回答的錨點。"
                    en += " Dual identity 「\(cite.value)」 anchors this reply."
                }
            }
            let snip = String(question.prefix(36))
            zh += "針對「\(snip)」：把傾向與節奏說清楚就好，地圖不是判決，也不是保證。（離線教育回應：僅依你已有的盤面事實整理。）"
            en += " On 「\(snip)」: name the tendency and tempo — a map, not a verdict or guarantee. (Offline educational reply.)"
            answerZh = zh
            answerEn = en
        }

        assertSafe(answerZh)
        assertSafe(answerEn)
        let primary = language == .en ? answerEn : answerZh
        let done = turnIndex >= maxTurnsPerEntry
        return ChartQAResponseDTO(
            answer: primary,
            answerZh: answerZh,
            answerEn: answerEn,
            citations: citations,
            systemsCited: systems(from: citations),
            grounded: grounded,
            safetyPassed: grounded,
            offline: true,
            sessionDone: done,
            turnsRemaining: max(0, maxTurnsPerEntry - turnIndex),
            closeMessageZh: done ? closeZh : nil,
            closeMessageEn: done ? closeEn : nil,
            exploreLessonHint: grounded ? nil : "explore_path",
            topic: topic,
            wordCount: wordCount(primary),
            quota: ChartQAQuotaDTO(
                isPremium: false,
                limit: freeDailyLimit,
                used: 0,
                remaining: freeDailyLimit,
                resetsOn: "local"
            ),
            entryId: entryId,
            turnIndex: turnIndex
        )
    }

    private static func offlineCitations(from facts: ChartQAFactsDTO) -> [ChartQACitationDTO] {
        var out: [ChartQACitationDTO] = []
        if let v = facts.dayMaster, !v.isEmpty {
            out.append(ChartQACitationDTO(system: "bazi", label: "日主", value: v))
        }
        if let v = facts.pillarsSummary, !v.isEmpty {
            out.append(ChartQACitationDTO(system: "bazi", label: "八字四柱", value: v))
        }
        if let v = facts.shishen, !v.isEmpty {
            out.append(ChartQACitationDTO(system: "bazi", label: "十神", value: v))
        }
        if let v = facts.mingGongStars, !v.isEmpty {
            out.append(ChartQACitationDTO(system: "ziwei", label: "命宮主星", value: v))
        }
        if let v = facts.palaceFocus, !v.isEmpty {
            out.append(ChartQACitationDTO(system: "ziwei", label: "宮位", value: v))
        }
        if let v = facts.starFocus, !v.isEmpty {
            out.append(ChartQACitationDTO(system: "ziwei", label: "星曜", value: v))
        }
        if let v = facts.dualIdentity, !v.isEmpty {
            out.append(ChartQACitationDTO(system: "dual", label: "雙盤身份", value: v))
        }
        return out
    }

    private static func systems(from citations: [ChartQACitationDTO]) -> [String] {
        var out: [String] = []
        for c in citations {
            if c.system == "bazi", !out.contains("bazi") { out.append("bazi") }
            else if c.system == "ziwei", !out.contains("ziwei") { out.append("ziwei") }
            else if c.system == "dual" {
                if !out.contains("bazi") { out.append("bazi") }
                if !out.contains("ziwei") { out.append("ziwei") }
            }
        }
        return out
    }

    // MARK: - Local daily quota (mirrors server when offline / guest)

    private static let quotaDayKey = "chart_qa.quota.day"
    private static let quotaUsedKey = "chart_qa.quota.used"

    static func localQuotaRemaining(
        isPremium: Bool,
        defaults: UserDefaults = .standard,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Int {
        let day = LocalCalendarDayStore.dayKey(for: now, calendar: calendar)
        let storedDay = defaults.string(forKey: quotaDayKey)
        let used = (storedDay == day) ? defaults.integer(forKey: quotaUsedKey) : 0
        let limit = isPremium ? premiumDailyLimit : freeDailyLimit
        return max(0, limit - used)
    }

    static func consumeLocalQuota(
        isPremium: Bool,
        defaults: UserDefaults = .standard,
        now: Date = Date(),
        calendar: Calendar = .current
    ) {
        let day = LocalCalendarDayStore.dayKey(for: now, calendar: calendar)
        let storedDay = defaults.string(forKey: quotaDayKey)
        let used = (storedDay == day) ? defaults.integer(forKey: quotaUsedKey) : 0
        defaults.set(day, forKey: quotaDayKey)
        defaults.set(used + 1, forKey: quotaUsedKey)
        _ = isPremium
    }

    static func resetLocalQuota(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: quotaDayKey)
        defaults.removeObject(forKey: quotaUsedKey)
    }
}

// Tiny helper so we don't pull Foundation regex extras into callers.
private extension String {
    func ranges(of pattern: String, options: NSString.CompareOptions) -> [Range<String.Index>] {
        var result: [Range<String.Index>] = []
        var search = startIndex..<endIndex
        while let found = range(of: pattern, options: options, range: search) {
            result.append(found)
            search = found.upperBound..<endIndex
        }
        return result
    }
}
