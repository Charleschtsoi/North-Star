import Foundation

/// 合盤 dual-score presentation as calm **相處節奏** weather (NS-105).
///
/// Parallel to Daily NS-88: map NS-36 numeric 八字 / 紫微 scores into soft bars +
/// agency labels (順暢 · 留意 · 可練習). Never ship a casino 0–100 fate ring as the
/// hero; optional overall / lens numbers stay behind 「細節」.
enum HepanRhythmScoreCopyBank {
    static let sectionTitleZh = "相處節奏"
    static let sectionTitleEn = "Shared rhythm"
    static let baziTitleZh = "八字節奏"
    static let baziTitleEn = "BaZi rhythm"
    static let ziweiTitleZh = "紫微節奏"
    static let ziweiTitleEn = "Zi Wei rhythm"
    static let detailControlZh = "細節"
    static let detailControlEn = "Details"
    static let detailOverallZh = "綜合參考（非排名）"
    static let detailOverallEn = "Combined reference (not a rank)"
    static let detailLensZh = "鏡頭取向參考"
    static let detailLensEn = "Lens leaning reference"
    static let freeFullNoteZh = "免費合盤同樣顯示完整雙盤節奏"
    static let freeFullNoteEn = "Free 合盤 still shows the full dual rhythm"
}

/// Agency weather band for one dual dimension — never destiny grades.
enum HepanRhythmBand: String, CaseIterable, Sendable, Equatable {
    /// Higher scores — shared pace feels open / smooth.
    case smooth
    /// Mid scores — notice pacing differences without doom.
    case notice
    /// Lower scores — practise communication (agency, not failure).
    case practice

    /// Traditional Chinese weather chip (繁中 primary) — AC: 順暢·留意·可練習.
    var labelZh: String {
        switch self {
        case .smooth: return "順暢"
        case .notice: return "留意"
        case .practice: return "可練習"
        }
    }

    var labelEn: String {
        switch self {
        case .smooth: return "Smooth"
        case .notice: return "Notice"
        case .practice: return "Practise"
        }
    }

    /// Quiet fill fraction for ink/gold bar (0…1) — no casino spin.
    var barFill: Double {
        switch self {
        case .smooth: return 0.86
        case .notice: return 0.58
        case .practice: return 0.36
        }
    }

    static func from(score: Int) -> HepanRhythmBand {
        switch score {
        case 70...: return .smooth
        case 50..<70: return .notice
        default: return .practice
        }
    }

    func label(language: AppPreferencesStore.Language) -> String {
        language == .en ? labelEn : labelZh
    }
}

/// One dual-system rhythm row (八字 or 紫微).
struct HepanRhythmMeter: Equatable, Identifiable, Sendable {
    let id: String
    let titleZh: String
    let titleEn: String
    /// Underlying NS-36 heuristic 0–100 — demoted; never hero fate %.
    let score: Int
    let band: HepanRhythmBand

    func title(language: AppPreferencesStore.Language) -> String {
        language == .en ? titleEn : titleZh
    }

    /// VoiceOver: 「八字節奏 · 順暢」 — agency, never 「不合婚」.
    var accessibilityLabelZh: String {
        "\(titleZh) · \(band.labelZh)"
    }

    var accessibilityLabelEn: String {
        "\(titleEn) · \(band.labelEn)"
    }
}

/// Full calm presentation for accepted 合盤 detail (NS-105).
struct HepanRhythmPresentation: Equatable, Sendable {
    let meters: [HepanRhythmMeter]
    let headlineZh: String
    let headlineEn: String?
    let factorLinesZh: [String]
    let factorLinesEn: [String]
    /// Demoted numeric overall (behind 「細節」 only).
    let overallScore: Int
    /// Demoted active-lens leaning (behind 「細節」 only).
    let lensScore: Int
    let lens: HepanRelationshipLens
    /// Always true for free 1-friend MVP — no paywall teaser that hides “bad news”.
    let showsFullDual: Bool

    func headline(language: AppPreferencesStore.Language) -> String {
        if language == .en, let headlineEn, !headlineEn.isEmpty {
            return headlineEn
        }
        return headlineZh
    }

    func factorLines(language: AppPreferencesStore.Language) -> [String] {
        language == .en ? factorLinesEn : factorLinesZh
    }

    /// Build weather rows + agency copy from one dual payload + active lens.
    ///
    /// Lens switch reweights emphasis without flipping to a pass/fail verdict.
    static func make(
        compare: CompatibilityCompareDTO,
        lens: HepanRelationshipLens,
        friendUsername: String,
        isPremium: Bool = false
    ) -> HepanRhythmPresentation {
        _ = isPremium // Free MVP still shows full dual — Premium does not unlock “truth”.
        let lensPresentation = HepanLensPresentation.make(
            compare: compare,
            lens: lens,
            friendUsername: friendUsername
        )
        let meters = HepanRhythmScoreMapper.meters(
            baziScore: compare.baziScore,
            ziweiScore: compare.ziweiScore
        )
        let presentation = HepanRhythmPresentation(
            meters: meters,
            headlineZh: lensPresentation.headlineZh,
            headlineEn: lensPresentation.headlineEn,
            factorLinesZh: Array(lensPresentation.factorLinesZh.prefix(4)),
            factorLinesEn: Array(lensPresentation.factorLinesEn.prefix(4)),
            overallScore: compare.overallScore,
            lensScore: lensPresentation.lensScore,
            lens: lens,
            showsFullDual: true
        )
        return presentation.scrubbed()
    }

    private func scrubbed() -> HepanRhythmPresentation {
        let zhOk = !HepanRhythmScoreMapper.containsBannedFragment(headlineZh)
            && factorLinesZh.allSatisfy { !HepanRhythmScoreMapper.containsBannedFragment($0) }
        let enOk = (headlineEn.map { !HepanRhythmScoreMapper.containsBannedFragment($0) } ?? true)
            && factorLinesEn.allSatisfy { !HepanRhythmScoreMapper.containsBannedFragment($0) }
        guard zhOk, enOk else {
            return HepanRhythmPresentation(
                meters: meters,
                headlineZh: "把合盤當成相處節奏的鏡子，不是判決。",
                headlineEn: "Read 合盤 as a shared rhythm — not a verdict.",
                factorLinesZh: ["可練習的溝通比分數更重要", "雙盤重疊是談資，不是合婚門檻"],
                factorLinesEn: [
                    "Practicable talk matters more than a score",
                    "Dual overlap is talkable, not a marriage gate",
                ],
                overallScore: overallScore,
                lensScore: lensScore,
                lens: lens,
                showsFullDual: true
            )
        }
        return self
    }
}

/// Maps NS-36 dual numerics → weather meters; owns ban list + Home/push anti-rank helpers.
enum HepanRhythmScoreMapper {
    /// Fear / marriage-gate fragments banned on 合盤 rhythm surfaces (NS-105 / NS-40 / NS-91).
    static let bannedFragments: [String] = [
        "不合婚", "大凶", "不宜往來", "不合盤", "注定不合",
        "不能在一起", "壞配", "差配", "配對失敗", "婚姻門檻",
        "合婚失敗", "命運已定", "無解",
        "bad match", "incompatible marriage", "doomed match", "fate %",
    ]

    static let preferredAgencyFragments: [String] = [
        "相處節奏",
        "可練習的溝通",
        "順暢",
        "留意",
        "可練習",
    ]

    static func meters(baziScore: Int, ziweiScore: Int) -> [HepanRhythmMeter] {
        [
            HepanRhythmMeter(
                id: "bazi",
                titleZh: HepanRhythmScoreCopyBank.baziTitleZh,
                titleEn: HepanRhythmScoreCopyBank.baziTitleEn,
                score: baziScore,
                band: HepanRhythmBand.from(score: baziScore)
            ),
            HepanRhythmMeter(
                id: "ziwei",
                titleZh: HepanRhythmScoreCopyBank.ziweiTitleZh,
                titleEn: HepanRhythmScoreCopyBank.ziweiTitleEn,
                score: ziweiScore,
                band: HepanRhythmBand.from(score: ziweiScore)
            ),
        ]
    }

    static func containsBannedFragment(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return bannedFragments.contains { lowered.contains($0.lowercased()) }
    }

    /// Friend Home / list must never sort by dual overall (NS-105).
    /// Returns the input order unchanged — documents the product rule in code.
    static func friendsWithoutScoreRanking<T>(_ friends: [T]) -> [T] {
        friends
    }

    /// Push / morning surfaces must never rank friends by romance / overall score.
    static let bannedRankingFragments: [String] = [
        "romance score",
        "愛情分數排名",
        "最差配對",
        "rankFriendsByLove",
        "sorted(by: { $0.romance",
        "sorted(by: { $0.overall",
        "overallScore)",
    ]
}
