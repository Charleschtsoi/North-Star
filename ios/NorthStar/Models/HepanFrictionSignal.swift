import Foundation

/// 合盤 「難處天氣」 friction detection + composition contract (NS-147).
///
/// Parallel to Daily NS-144 hard-day: challenging 相處節奏 is **weather between
/// people**, not a doomed-relationship verdict. Detected from the existing 合盤
/// payload (NS-105 rhythm meters / NS-36 dual scores) — no new fate % UI, no
/// rewritten scoring math. Easy pairs leave the normal 合盤 layout unchanged.
enum HepanFrictionSignal {
    /// Analytics — friction composition painted (outside `coreFunnel`).
    static let shownEvent = "hepan_friction_shown"
    /// Analytics — user tapped the single 「可選」 care move.
    static let optionalMoveTappedEvent = "hepan_friction_optional_move_tapped"

    /// Low-band rhythm meters that count toward friction (NS-105).
    ///
    /// Thresholds (documented for QA / product):
    /// - `.smooth` ≥ 70, `.notice` 50..<70, `.practice` < 50
    /// - Low bands = `{notice, practice}` (bottom two of three weather bands)
    /// - Friction when **≥ ``lowMeterMinimum``** meters land in low bands
    ///   **or** primary 沖/刑-class friction (any `.practice` meter — NS-36
    ///   clash / punishment / harm pressure collapses scores into practice).
    static let lowBands: Set<HepanRhythmBand> = [.notice, .practice]

    /// Minimum low-band meter count that alone triggers friction.
    static let lowMeterMinimum = 2

    /// Copy / UI fragments banned on 合盤 friction surfaces (NS-147 / NS-105 / NS-51).
    ///
    /// Covers doom verdicts, soulmate %, marriage-gate language, and fear FOMO —
    /// never render these strings on the friction card.
    static let bannedFragments: [String] = [
        "不合",
        "不合婚",
        "不合盤",
        "大凶",
        "注定分手",
        "注定不合",
        "你們注定",
        "無緣",
        "不能在一起",
        "壞配",
        "差配",
        "配對失敗",
        "合婚失敗",
        "婚姻門檻",
        "soulmate %",
        "soulmate%",
        "fate %",
        "fate%",
        "romance score",
        "愛情分數",
        "最差配對",
        "不宜往來",
        "命運已定",
        "無解",
        "壞運",
        "保證獲利",
        "治病",
        "會死",
        "紅警報",
        "red-alert",
        "streak",
        "錯過就",
        "再不看會",
        "買開運",
        "改運商品",
        "bad match",
        "doomed match",
        "incompatible marriage",
    ]

    // MARK: - Soft copy

    enum SoftCopy {
        static let weatherLabelZh = "難處天氣"
        static let weatherLabelEn = "Friction weather"
        static let optionalChipZh = "可選"
        static let optionalChipEn = "Optional"
        static let freeReadableZh = "免費可讀"
        static let freeReadableEn = "Free to read"
        static let provenanceHopZh = "何以如此"
        static let provenanceHopEn = "Why this"
        static let mutedNoteZh = "相處天氣，不是判決"
        static let mutedNoteEn = "Shared weather, not a verdict"
        static let fallbackLeadZh = "節奏偏緊——先把力氣留給一句溫和的話就好。"
        static let fallbackLeadEn = "Pace feels tight — save energy for one kind line."
        static let fallbackMoveZh = "先聽完再說一次「我懂了」"
        static let fallbackMoveEn = "Finish listening, then say “I hear you.”"
    }

    // MARK: - Evaluation

    /// Why a pair counted as friction (for analytics / QA).
    enum Trigger: String, Equatable, Sendable {
        case lowMeters = "low_meters"
        /// Primary 沖/刑-class proxy: any `.practice` rhythm meter.
        case primaryChongXing = "primary_chong_xing"
        case both = "both"
    }

    /// Result of evaluating a 合盤 payload for friction presentation.
    struct Evaluation: Equatable, Sendable {
        let isFriction: Bool
        let trigger: Trigger?
        let lowMeterCount: Int
        let hasPrimaryChongXing: Bool

        static let ease = Evaluation(
            isFriction: false,
            trigger: nil,
            lowMeterCount: 0,
            hasPrimaryChongXing: false
        )
    }

    /// Resolved friction composition ready for UI (`nil` when ease).
    struct Composition: Equatable, Sendable {
        let leadZh: String
        let optionalMoveZh: String
        let trigger: Trigger
        let lowMeterCount: Int
        let hasPrimaryChongXing: Bool
        let lens: HepanRelationshipLens

        var weatherLabelZh: String { SoftCopy.weatherLabelZh }
        var optionalChipZh: String { SoftCopy.optionalChipZh }
    }

    // MARK: - Detection

    /// Pure friction check from existing dual scores (NS-36 / NS-105 meters).
    static func evaluate(
        baziScore: Int,
        ziweiScore: Int
    ) -> Evaluation {
        let meters = HepanRhythmScoreMapper.meters(
            baziScore: baziScore,
            ziweiScore: ziweiScore
        )
        let lowCount = meters.filter { lowBands.contains($0.band) }.count
        let hasChong = meters.contains { $0.band == .practice }
        let lowHit = lowCount >= lowMeterMinimum
        guard lowHit || hasChong else {
            return Evaluation(
                isFriction: false,
                trigger: nil,
                lowMeterCount: lowCount,
                hasPrimaryChongXing: false
            )
        }
        let trigger: Trigger
        switch (lowHit, hasChong) {
        case (true, true): trigger = .both
        case (true, false): trigger = .lowMeters
        case (false, true): trigger = .primaryChongXing
        case (false, false): return .ease
        }
        return Evaluation(
            isFriction: true,
            trigger: trigger,
            lowMeterCount: lowCount,
            hasPrimaryChongXing: hasChong
        )
    }

    /// Convenience from a compare DTO.
    static func evaluate(compare: CompatibilityCompareDTO) -> Evaluation {
        evaluate(baziScore: compare.baziScore, ziweiScore: compare.ziweiScore)
    }

    /// Convenience from rhythm presentation meters.
    static func evaluate(presentation: HepanRhythmPresentation) -> Evaluation {
        let bazi = presentation.meters.first(where: { $0.id == "bazi" })?.score
            ?? presentation.meters.first?.score
            ?? 0
        let ziwei = presentation.meters.first(where: { $0.id == "ziwei" })?.score
            ?? presentation.meters.dropFirst().first?.score
            ?? 0
        return evaluate(baziScore: bazi, ziweiScore: ziwei)
    }

    /// Convenience — `evaluate(…).isFriction`.
    static func isFriction(compare: CompatibilityCompareDTO) -> Bool {
        evaluate(compare: compare).isFriction
    }

    static func isFriction(presentation: HepanRhythmPresentation) -> Bool {
        evaluate(presentation: presentation).isFriction
    }

    /// Build composition when friction; `nil` keeps ease layout unchanged.
    static func composition(
        from compare: CompatibilityCompareDTO,
        lens: HepanRelationshipLens,
        friendUsername: String
    ) -> Composition? {
        let evaluation = evaluate(compare: compare)
        guard evaluation.isFriction, let trigger = evaluation.trigger else { return nil }
        let presentation = HepanRhythmPresentation.make(
            compare: compare,
            lens: lens,
            friendUsername: friendUsername
        )
        let lead = sanitizeLead(
            presentation.headlineZh,
            lens: lens
        )
        let move = sanitizeMove(primaryOptionalMove(lens: lens))
        return Composition(
            leadZh: lead,
            optionalMoveZh: move,
            trigger: trigger,
            lowMeterCount: evaluation.lowMeterCount,
            hasPrimaryChongXing: evaluation.hasPrimaryChongXing,
            lens: lens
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

    /// Lead sentence — prefer lens headline when safe; else calm lens-aware fallback.
    ///
    /// Doom / fate-% headlines are replaced wholesale so leftover punctuation
    /// never ships as the lead. Never upgrades 友情 into romantic fatalism.
    static func sanitizeLead(_ headline: String, lens: HepanRelationshipLens) -> String {
        let trimmed = headline.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallback = fallbackLead(for: lens)
        if trimmed.isEmpty || containsBannedFragment(trimmed) {
            return fallback
        }
        // Friendship lens must never inherit romantic fatalism fragments.
        if lens == .friendship, containsRomanticFatalism(trimmed) {
            return SoftCopy.fallbackLeadZh
        }
        let cleaned = sanitize(trimmed)
        return cleaned.isEmpty ? fallback : cleaned
    }

    /// One 「可選」 care move — lens-aware agency (NS-89 voice); never fear weapon.
    static func primaryOptionalMove(lens: HepanRelationshipLens) -> String {
        switch lens {
        case .friendship:
            return "今天可選：一句問候，不必交代全部"
        case .love:
            return SoftCopy.fallbackMoveZh
        case .career:
            return "今天可選：只對齊一件交付，其餘明天再說"
        }
    }

    static func sanitizeMove(_ phrase: String) -> String {
        let trimmed = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || containsBannedFragment(trimmed) {
            return SoftCopy.fallbackMoveZh
        }
        let cleaned = sanitize(trimmed)
        return cleaned.isEmpty ? SoftCopy.fallbackMoveZh : cleaned
    }

    static func fallbackLead(for lens: HepanRelationshipLens) -> String {
        switch lens {
        case .friendship:
            return "節奏偏緊——和朋友留一句輕的確認就好，不必一次說完。"
        case .love:
            return SoftCopy.fallbackLeadZh
        case .career:
            return "協作偏緊——先對齊一件可完成的小事，再談其餘。"
        }
    }

    /// Romantic fatalism cues that must not leak into 友情 framing.
    static func containsRomanticFatalism(_ text: String) -> Bool {
        let cues = ["分手", "姻緣無望", "沒有未來", "soulmate", "永遠不合", "合婚"]
        let lowered = text.lowercased()
        return cues.contains { lowered.contains($0.lowercased()) }
    }

    /// Friction chrome mutes low bands further — never cinnabar / strobe.
    static func meterOpacity(for band: HepanRhythmBand, isFriction: Bool) -> Double {
        guard isFriction, lowBands.contains(band) else { return 1.0 }
        return band == .practice ? 0.55 : 0.72
    }

    // MARK: - Approved friction line pool (useful friction, never doom)

    /// Curated 繁中 friction leads — care-oriented; never totalizing doom.
    static let approvedFrictionLeadsZh: [String] = [
        "節奏偏緊——先把力氣留給一句溫和的話就好。",
        "相處天氣在拉扯：先聽完，再決定要不要回應。",
        "摩擦不是判決——選一個可選的小步就夠了。",
        "今天適合慢半拍：少推進一點，多留一點空間。",
        "難處天氣：給彼此一個具體的界線，而不是空白的恐懼。",
        "雙盤步調不一——先對齊一件小事，其餘可以明天。",
    ]

    /// Curated 「可選」 care moves (agency language; lens-safe).
    static let approvedFrictionMovesZh: [String] = [
        "先聽完再說一次「我懂了」",
        "把一個會話延到雙方都有空再說",
        "只回覆一件真正需要回覆的事",
        "先寫下今天唯一要守住的界線",
        "用一句問候代替一場硬談",
    ]

    // MARK: - QA fixture pack (≥5 friction + ≥5 ease)

    /// Golden friction compare fixtures for snapshot / moderation QA.
    static let frictionFixtures: [(id: String, bazi: Int, ziwei: Int)] = [
        (id: "friction-both-practice", bazi: 42, ziwei: 45),
        (id: "friction-both-notice", bazi: 55, ziwei: 58),
        (id: "friction-one-practice", bazi: 40, ziwei: 78),
        (id: "friction-mixed-low", bazi: 48, ziwei: 62),
        (id: "friction-notice-practice", bazi: 52, ziwei: 44),
        (id: "friction-both-border", bazi: 49, ziwei: 50),
    ]

    /// Golden ease fixtures — must **not** trigger friction composition.
    static let easeFixtures: [(id: String, bazi: Int, ziwei: Int)] = [
        (id: "ease-both-smooth", bazi: 82, ziwei: 78),
        (id: "ease-smooth-notice", bazi: 75, ziwei: 65),
        (id: "ease-both-high", bazi: 88, ziwei: 90),
        (id: "ease-one-notice", bazi: 72, ziwei: 60),
        (id: "ease-border-smooth", bazi: 70, ziwei: 71),
        (id: "ease-aligned", bazi: 76, ziwei: 74),
    ]

    /// Doom samples that moderation **must** reject on friction surfaces.
    static let doomSamples: [String] = [
        "你們注定分手，不合婚。",
        "大凶配對，不宜往來。",
        "soulmate % 只有 12，壞配。",
        "命運已定——無緣。",
        "保證獲利，否則會死。",
    ]

    /// Build a minimal compare DTO for fixture / unit tests (no birth fields).
    static func fixtureCompare(
        bazi: Int,
        ziwei: Int,
        summaryZh: String = "相處節奏 QA fixture"
    ) -> CompatibilityCompareDTO {
        let overall = Int(round(Double(bazi + ziwei) / 2.0))
        return CompatibilityCompareDTO(
            overallScore: overall,
            baziScore: bazi,
            ziweiScore: ziwei,
            category: HepanCategory.friendship.rawValue,
            categoryScore: overall,
            categories: [
                HepanCategory.friendship.rawValue: overall,
                HepanCategory.love.rawValue: max(0, overall - 2),
                HepanCategory.career.rawValue: overall,
            ],
            categoryLabels: HepanCategory.allCases.map(\.rawValue),
            summaryZh: summaryZh
        )
    }
}
