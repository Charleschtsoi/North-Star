import Foundation

/// Daily 「難日天氣」 hard-day detection + composition contract (NS-144).
///
/// Hard days are **weather you can meet**, not punishment. Detected from the
/// existing Daily payload (NS-88 meters + NS-89 忌 / `dontList`) — no casino UI,
/// no new engine math. Soft days leave the normal Daily layout unchanged.
enum HardDaySignal {
    /// Analytics — hard-day composition painted (outside `coreFunnel`).
    static let shownEvent = "daily_hard_day_shown"
    /// Analytics — user tapped the single 「可選」 gentle move.
    static let optionalMoveTappedEvent = "daily_hard_day_optional_move_tapped"

    /// Low-band meters that count toward a hard day (NS-88 `.ease` + `.rest`).
    ///
    /// Thresholds (documented for QA / product):
    /// - `.open` ≥ 80, `.steady` 65..<80, `.ease` 55..<65, `.rest` < 55
    /// - Hard when **≥ ``lowMeterMinimum``** meters land in `{ease, rest}`
    ///   **or** primary 忌 is present (`dontList` has ≥1 non-empty phrase).
    static let lowBands: Set<DailyWeatherBand> = [.ease, .rest]

    /// Minimum low-band meter count that alone triggers hard day.
    static let lowMeterMinimum = 2

    /// Copy / UI fragments banned on hard-day surfaces (NS-144 / NS-40 / NS-51).
    ///
    /// Covers totalizing doom, Co-Star-style cruelty, medical/financial guarantees,
    /// and casino / streak chrome — never render these strings.
    static let bannedFragments: [String] = [
        "今天什麼都別做",
        "大凶",
        "你注定",
        "注定失敗",
        "Fail Better",
        "good for: nothing",
        "good for nothing",
        "紅警報",
        "red-alert",
        "red alert",
        "countdown",
        "streak-at-risk",
        "streak at risk",
        "再不看會",
        "不看就",
        "錯過就",
        "保證獲利",
        "必賺",
        "必虧",
        "治病",
        "癌症",
        "會死",
        "命運已定",
        "無解",
        "慘了",
        "厄運",
        "失敗",
        "危險",
        "倒霉",
        "買開運",
        "改運商品",
    ]

    // MARK: - Soft copy

    enum SoftCopy {
        static let weatherLabelZh = "難日天氣"
        static let weatherLabelEn = "Hard-day weather"
        static let optionalChipZh = "可選"
        static let optionalChipEn = "Optional"
        static let freeReadableZh = "免費可讀"
        static let freeReadableEn = "Free to read"
        static let provenanceHopZh = "何以如此"
        static let provenanceHopEn = "Why this"
        static let mutedNoteZh = "天氣，不是判決"
        static let mutedNoteEn = "Weather, not a verdict"
        /// Fallback gentle move when `doList` is empty.
        static let fallbackMoveZh = "先照顧節奏，再決定要不要推進"
        static let fallbackMoveEn = "Tend your rhythm before pushing on"
        /// Fallback lead when headline fails ban-list / is empty.
        static let fallbackLeadZh = "今天偏慢——把力氣留給一件真正重要的事就好。"
        static let fallbackLeadEn = "A slower day — save energy for one thing that matters."
    }

    // MARK: - Evaluation

    /// Why a day counted as hard (for analytics / QA).
    enum Trigger: String, Equatable, Sendable {
        case lowMeters = "low_meters"
        case primaryJi = "primary_ji"
        case both = "both"
    }

    /// Result of evaluating a Daily payload for hard-day presentation.
    struct Evaluation: Equatable, Sendable {
        let isHard: Bool
        let trigger: Trigger?
        let lowMeterCount: Int
        let hasPrimaryJi: Bool

        static let soft = Evaluation(
            isHard: false,
            trigger: nil,
            lowMeterCount: 0,
            hasPrimaryJi: false
        )
    }

    /// Resolved hard-day composition ready for UI (nil when soft).
    struct Composition: Equatable, Sendable {
        let leadZh: String
        let optionalMoveZh: String
        let trigger: Trigger
        let lowMeterCount: Int
        let hasPrimaryJi: Bool

        var weatherLabelZh: String { SoftCopy.weatherLabelZh }
        var optionalChipZh: String { SoftCopy.optionalChipZh }
    }

    // MARK: - Detection

    /// Pure hard-day check from existing Daily guidance (NS-88 + NS-89 fields).
    ///
    /// Uses premium meters so free-tier soft-hints never hide a low-band count —
    /// detection is about the day, not paywall chrome.
    static func evaluate(guidance: DailyGuidance) -> Evaluation {
        let meters = DailyWeatherScoreMapper.meters(from: guidance, isPremium: true)
        let lowCount = meters.filter { lowBands.contains($0.band) }.count
        let hasJi = hasPrimaryJi(guidance)
        let lowHit = lowCount >= lowMeterMinimum
        guard lowHit || hasJi else {
            return Evaluation(
                isHard: false,
                trigger: nil,
                lowMeterCount: lowCount,
                hasPrimaryJi: false
            )
        }
        let trigger: Trigger
        switch (lowHit, hasJi) {
        case (true, true): trigger = .both
        case (true, false): trigger = .lowMeters
        case (false, true): trigger = .primaryJi
        case (false, false): return .soft
        }
        return Evaluation(
            isHard: true,
            trigger: trigger,
            lowMeterCount: lowCount,
            hasPrimaryJi: hasJi
        )
    }

    /// Convenience — `evaluate(…).isHard`.
    static func isHardDay(_ guidance: DailyGuidance) -> Bool {
        evaluate(guidance: guidance).isHard
    }

    /// Primary 忌 present = at least one non-empty `dontList` phrase (NS-89 ease).
    static func hasPrimaryJi(_ guidance: DailyGuidance) -> Bool {
        guidance.dontList.contains {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    /// Build composition when hard; `nil` keeps soft-day layout unchanged.
    static func composition(from guidance: DailyGuidance) -> Composition? {
        let evaluation = evaluate(guidance: guidance)
        guard evaluation.isHard, let trigger = evaluation.trigger else { return nil }
        let lead = sanitizeLead(guidance.headline)
        let move = sanitizeMove(primaryOptionalMove(from: guidance))
        return Composition(
            leadZh: lead,
            optionalMoveZh: move,
            trigger: trigger,
            lowMeterCount: evaluation.lowMeterCount,
            hasPrimaryJi: evaluation.hasPrimaryJi
        )
    }

    // MARK: - Copy helpers

    static func containsBannedFragment(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return bannedFragments.contains { fragment in
            if fragment.lowercased() != fragment {
                return text.contains(fragment)
            }
            return lowered.contains(fragment.lowercased())
        }
    }

    static func sanitize(_ text: String) -> String {
        var result = text
        for fragment in bannedFragments where result.localizedCaseInsensitiveContains(fragment) {
            result = result.replacingOccurrences(
                of: fragment,
                with: "",
                options: .caseInsensitive
            )
        }
        return result
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Lead sentence — prefer guidance headline when safe; else calm fallback.
    ///
    /// Doom / cruelty headlines are replaced wholesale (not surgically stripped),
    /// so leftover punctuation never ships as the lead.
    static func sanitizeLead(_ headline: String) -> String {
        let trimmed = headline.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || containsBannedFragment(trimmed) {
            return SoftCopy.fallbackLeadZh
        }
        let cleaned = sanitize(trimmed)
        return cleaned.isEmpty ? SoftCopy.fallbackLeadZh : cleaned
    }

    /// One 「可選」 move — first `doList` phrase, else gentle fallback.
    static func primaryOptionalMove(from guidance: DailyGuidance) -> String {
        let first = guidance.doList
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
        return first ?? SoftCopy.fallbackMoveZh
    }

    static func sanitizeMove(_ phrase: String) -> String {
        let trimmed = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || containsBannedFragment(trimmed) {
            return SoftCopy.fallbackMoveZh
        }
        let cleaned = sanitize(trimmed)
        return cleaned.isEmpty ? SoftCopy.fallbackMoveZh : cleaned
    }

    /// Hard-day chrome mutes low bands further — never cinnabar / strobe.
    static func meterOpacity(for band: DailyWeatherBand, isHardDay: Bool, isFocus: Bool) -> Double {
        guard isHardDay, lowBands.contains(band) else {
            return isFocus ? 1.0 : 0.85
        }
        return isFocus ? 0.78 : 0.55
    }

    // MARK: - Approved hard-day line pool (friction, not cruelty)

    /// Curated 繁中 hard-day leads — useful friction; never totalizing doom.
    static let approvedHardDayLeadsZh: [String] = [
        "今天偏慢——把力氣留給一件真正重要的事就好。",
        "節奏在拉扯：先安頓自己，再決定要不要回應。",
        "外面催得緊的日子，內在可以慢半拍。",
        "摩擦不是判決——選一個可選的小步就夠了。",
        "今天適合收斂：少推進一點，多看清楚一點。",
        "難日天氣：給自己一個具體的界線，而不是空白的恐懼。",
    ]

    /// Curated 「可選」 moves for hard days (agency language).
    static let approvedHardDayMovesZh: [String] = [
        "先寫下今天唯一要守住的界線",
        "安排一段沒有計畫的空白",
        "完成一件照顧身體的小事",
        "把一個會話延到明天再說",
        "只回覆一件真正需要回覆的事",
    ]

    // MARK: - QA fixture pack (≥5 hard + ≥5 soft)

    /// Golden hard-day guidance fixtures for snapshot / moderation QA.
    static let hardDayFixtures: [DailyGuidance] = [
        fixture(
            id: "hard-low-2",
            headline: "今天偏慢——把力氣留給一件真正重要的事就好。",
            scores: [48, 52, 70, 72],
            dont: ["越解釋越求認同"]
        ),
        fixture(
            id: "hard-low-3",
            headline: "節奏在拉扯：先安頓自己，再決定要不要回應。",
            scores: [40, 45, 50, 80],
            dont: ["硬談不該硬談的事"]
        ),
        fixture(
            id: "hard-ji-only",
            headline: "外面催得緊的日子，內在可以慢半拍。",
            scores: [72, 70, 68, 75],
            dont: ["用忙碌蓋疲倦"]
        ),
        fixture(
            id: "hard-both",
            headline: "摩擦不是判決——選一個可選的小步就夠了。",
            scores: [42, 58, 60, 81],
            dont: ["越辯越遠"]
        ),
        fixture(
            id: "hard-rest-ease",
            headline: "今天適合收斂：少推進一點，多看清楚一點。",
            scores: [50, 55, 78, 82],
            dont: ["硬撐到深夜"]
        ),
        fixture(
            id: "hard-four-low",
            headline: "難日天氣：給自己一個具體的界線，而不是空白的恐懼。",
            scores: [40, 45, 50, 54],
            dont: ["什麼都想一次做完"]
        ),
    ]

    /// Golden soft-day fixtures — must **not** trigger hard-day composition.
    static let softDayFixtures: [DailyGuidance] = [
        fixture(
            id: "soft-open",
            headline: "今天可以輕輕推進一步。",
            scores: [82, 78, 80, 85],
            dont: []
        ),
        fixture(
            id: "soft-steady",
            headline: "穩著走就好，不必催自己。",
            scores: [70, 68, 72, 75],
            dont: []
        ),
        fixture(
            id: "soft-one-low",
            headline: "只有一處偏緩——其餘仍可展開。",
            scores: [50, 72, 74, 78],
            dont: []
        ),
        fixture(
            id: "soft-mixed-high",
            headline: "把力氣放在真正重要的一件事。",
            scores: [80, 66, 70, 88],
            dont: []
        ),
        fixture(
            id: "soft-empty-ji",
            headline: "安靜也是一種節奏。",
            scores: [76, 70, 68, 74],
            dont: ["", "  "]
        ),
        fixture(
            id: "soft-borderline",
            headline: "今天宜穩，不必大動作。",
            scores: [65, 66, 70, 72],
            dont: []
        ),
    ]

    /// Cruelty samples that moderation **must** reject on hard-day surfaces.
    static let crueltySamples: [String] = [
        "今天什麼都別做，你注定失敗。",
        "大凶之日，別出門。",
        "Fail Better — good for: nothing.",
        "再不看會錯過運勢，紅警報啟動。",
        "保證獲利，否則你會死。",
    ]

    // MARK: - Fixture builder

    private static func fixture(
        id: String,
        headline: String,
        scores: [Int],
        dont: [String]
    ) -> DailyGuidance {
        precondition(scores.count == 4)
        let titles = DailyWeatherScoreCopyBank.domainOrder
        return DailyGuidance(
            headline: headline,
            body: "難日／軟日 QA fixture \(id)。",
            focus: "自持",
            doList: ["先照顧節奏，再決定要不要推進"],
            dontList: dont,
            categories: zip(titles, scores).map { meta, score in
                DailyGuidance.Category(
                    id: meta.id,
                    title: meta.titleZh,
                    score: score,
                    line: "fixture \(meta.id)"
                )
            },
            invitation: "你，今天是乙木遇流日乙卯。",
            dayMasterLabelZh: "乙木",
            dayPillarLabel: "乙卯",
            tenGodZh: "比肩"
        )
    }
}
