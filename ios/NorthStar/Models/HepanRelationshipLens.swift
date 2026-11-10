import Foundation

/// Relationship presentation lens for 合盤 detail (NS-91).
///
/// One dual score payload (NS-36) stays fixed; this lens reweights
/// headlines, factor emphasis, and NS-67 「今日可聊」 prompts without
/// reloading. Default is 友情 so siblings / friends never open into a
/// marriage-gate frame.
enum HepanRelationshipLens: String, CaseIterable, Identifiable, Codable, Sendable {
    case friendship = "友情"
    case love = "愛情"
    case career = "事業夥伴"

    var id: String { rawValue }

    /// Segmented control order: 友情 (default) → 愛情 → 事業夥伴.
    static let segmentOrder: [HepanRelationshipLens] = [.friendship, .love, .career]

    /// Product default on first open of each friendship.
    static let `default`: HepanRelationshipLens = .friendship

    /// Analytics / API value (繁中 raw).
    var analyticsValue: String { rawValue }

    var labelZh: String { rawValue }

    var labelEn: String {
        switch self {
        case .friendship: return "Friendship"
        case .love: return "Love"
        case .career: return "Career partners"
        }
    }

    func label(language: AppPreferencesStore.Language) -> String {
        language == .en ? labelEn : labelZh
    }

    /// Map to existing HepanCategory (NS-35) for compare API requests.
    var category: HepanCategory {
        switch self {
        case .friendship: return .friendship
        case .love: return .love
        case .career: return .career
        }
    }

    init(category: HepanCategory) {
        switch category {
        case .friendship: self = .friendship
        case .love: self = .love
        case .career: self = .career
        }
    }

    /// Palace / theme emphasis keys shown under the headline (not doom ranks).
    var emphasisThemesZh: [String] {
        switch self {
        case .friendship:
            return ["交友", "福德", "相處節奏"]
        case .love:
            return ["夫妻宮", "感情", "可練習的溝通"]
        case .career:
            return ["官祿", "財帛", "助力"]
        }
    }

    var emphasisThemesEn: [String] {
        switch self {
        case .friendship:
            return ["Friends palace", "Virtue", "Shared rhythm"]
        case .love:
            return ["Spouse palace", "Affection", "Practicable talk"]
        case .career:
            return ["Career palace", "Wealth", "Mutual support"]
        }
    }

    func emphasisThemes(language: AppPreferencesStore.Language) -> [String] {
        language == .en ? emphasisThemesEn : emphasisThemesZh
    }
}

/// Localization keys for the relationship lens chrome (NS-91).
enum HepanRelationshipLensKeys {
    static let controlLabel = "hepan_lens.control_label"
    static let all: [String] = [controlLabel]
}

enum HepanRelationshipLensL10n {
    private static let zhHant: [String: String] = [
        HepanRelationshipLensKeys.controlLabel: "關係鏡頭",
    ]

    private static let en: [String: String] = [
        HepanRelationshipLensKeys.controlLabel: "Relationship lens",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }
}

/// Presentation slice derived from one dual compare payload + active lens.
struct HepanLensPresentation: Equatable, Sendable {
    let lens: HepanRelationshipLens
    /// Primary headline (繁中).
    let headlineZh: String
    /// Optional English secondary headline.
    let headlineEn: String?
    /// Emphasized factor lines under the headline (agency, not gates).
    let factorLinesZh: [String]
    let factorLinesEn: [String]
    /// Score for the active lens category (from payload; not a romance rank).
    let lensScore: Int

    func headline(language: AppPreferencesStore.Language) -> String {
        if language == .en, let headlineEn, !headlineEn.isEmpty {
            return headlineEn
        }
        return headlineZh
    }

    func factorLines(language: AppPreferencesStore.Language) -> [String] {
        language == .en ? factorLinesEn : factorLinesZh
    }

    /// Build presentation without mutating underlying dual math.
    static func make(
        compare: CompatibilityCompareDTO,
        lens: HepanRelationshipLens,
        friendUsername: String
    ) -> HepanLensPresentation {
        let score = compare.categories[lens.rawValue] ?? compare.categoryScore
        let bazi = compare.baziScore
        let ziwei = compare.ziweiScore

        let (headlineZh, headlineEn) = Self.headline(
            lens: lens,
            friendUsername: friendUsername,
            lensScore: score,
            bazi: bazi,
            ziwei: ziwei
        )
        let factors = Self.factorLines(lens: lens, bazi: bazi, ziwei: ziwei, lensScore: score)

        let presentation = HepanLensPresentation(
            lens: lens,
            headlineZh: headlineZh,
            headlineEn: headlineEn,
            factorLinesZh: factors.map(\.0),
            factorLinesEn: factors.map(\.1),
            lensScore: score
        )
        return presentation.scrubbed()
    }

    private static func headline(
        lens: HepanRelationshipLens,
        friendUsername: String,
        lensScore: Int,
        bazi: Int,
        ziwei: Int
    ) -> (String, String) {
        // NS-105 — keep agency headlines free of casino % / fate-ring framing.
        // Numeric leanings stay demoted behind 「細節」 in HepanRhythmScoreView.
        _ = lensScore
        _ = bazi
        _ = ziwei
        switch lens {
        case .friendship:
            return (
                "與 @\(friendUsername) 的友情鏡頭：相處節奏偏溫和",
                "Friendship lens with @\(friendUsername): a gentle shared rhythm"
            )
        case .love:
            return (
                "愛情鏡頭：可練習的溝通比分數更重要",
                "Love lens: practicable talk matters more than a score"
            )
        case .career:
            return (
                "事業夥伴鏡頭：看助力與協作節奏",
                "Career-partner lens: mutual support and work rhythm"
            )
        }
    }

    private static func factorLines(
        lens: HepanRelationshipLens,
        bazi: Int,
        ziwei: Int,
        lensScore: Int
    ) -> [(String, String)] {
        // Dual numerics demoted to HepanRhythm 「細節」 (NS-105) — factors stay talkable.
        _ = bazi
        _ = ziwei
        _ = lensScore
        switch lens {
        case .friendship:
            return [
                ("雙盤重疊是談資，不是合婚門檻", "Dual overlap is talkable — not a marriage gate"),
                ("強調：交友／福德 — 聊聊共享節奏，不必排名", "Focus: friends / virtue — share rhythm, never rank"),
                ("把差異當成可練習的溝通", "Treat difference as practicable talk"),
            ]
        case .love:
            return [
                ("契合與張力可以一起看見，不必宣判", "See fit and tension together — no verdict"),
                ("強調：夫妻宮／感情 — 問感受，不宣判合不合", "Focus: spouse palace / affection — ask feelings, don’t judge fit"),
                ("可練習的溝通勝過注定論", "Practicable talk beats fatalism"),
            ]
        case .career:
            return [
                ("協作節奏優先於勝負排名", "Collaboration rhythm before win/lose ranks"),
                ("強調：官祿／財帛／助力 — 協作節奏優先", "Focus: career / wealth / support — collaboration first"),
                ("找彼此能補上的一角", "Find the corner each can cover"),
            ]
        }

    private func scrubbed() -> HepanLensPresentation {
        let zhOk = !HepanRelationshipLensCopy.containsBannedJudgment(headlineZh)
            && factorLinesZh.allSatisfy { !HepanRelationshipLensCopy.containsBannedJudgment($0) }
        let enOk = (headlineEn.map { !HepanRelationshipLensCopy.containsBannedJudgment($0) } ?? true)
            && factorLinesEn.allSatisfy { !HepanRelationshipLensCopy.containsBannedJudgment($0) }
        guard zhOk, enOk else {
            return HepanLensPresentation(
                lens: lens,
                headlineZh: "把合盤當成相處節奏的鏡子，不是判決。",
                headlineEn: "Read 合盤 as a mirror of shared rhythm — not a verdict.",
                factorLinesZh: ["可練習的溝通比分數更重要"],
                factorLinesEn: ["Practicable talk matters more than a score"],
                lensScore: lensScore
            )
        }
        return self
    }
}

/// Judgment / fear fragments banned from lens copy banks (NS-91 + NS-40).
enum HepanRelationshipLensCopy {
    static let bannedJudgmentFragments: [String] = [
        "不合婚",
        "大凶",
        "不宜往來",
        "不合盤",
        "注定不合",
        "不能在一起",
        "壞配",
        "差配",
        "配對失敗",
        "婚姻門檻",
        "合婚失敗",
        "bad match",
        "incompatible marriage",
        "doomed match",
    ]

    /// Preferred agency phrases the product leans on.
    static let preferredAgencyFragments: [String] = [
        "相處節奏",
        "可練習的溝通",
    ]

    static func containsBannedJudgment(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return bannedJudgmentFragments.contains { fragment in
            lowered.contains(fragment.lowercased())
        }
    }
}

/// Remembers last relationship lens per friendship locally (NS-91).
///
/// Default 友情 on first open of each pair. Survives process restarts via UserDefaults.
@MainActor
final class HepanLensPreferenceStore {
    static let shared = HepanLensPreferenceStore()

    private let defaults: UserDefaults
    private let prefix = "hepan.lens."

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func lens(for friendId: String) -> HepanRelationshipLens {
        let key = prefix + friendId
        guard let raw = defaults.string(forKey: key),
              let lens = HepanRelationshipLens(rawValue: raw)
        else {
            return .default
        }
        return lens
    }

    func setLens(_ lens: HepanRelationshipLens, for friendId: String) {
        defaults.set(lens.rawValue, forKey: prefix + friendId)
    }

    /// Test helper — clear remembered lens for a friend.
    func clear(for friendId: String) {
        defaults.removeObject(forKey: prefix + friendId)
    }
}
