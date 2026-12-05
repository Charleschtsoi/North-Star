import Foundation

/// Daily score presentation as calm **weather / 氣象** conditions (NS-88).
///
/// Product Spec §3.3 lists 事業 / 財運 / 感情 / 健康. The offline BaZi daily brief
/// (NS-73/74) ships **事業 / 感情 / 體力 / 心情** — we keep that copy bank so meters
/// stay consistent with engine lines and widgets. Spec 財運≈體力 (resource pace),
/// Spec 健康≈心情 (inner weather); document only — do not dual-label in UI.
enum DailyWeatherScoreCopyBank {
    /// Chosen meter titles (繁中 primary) — matches `BaZiDailyEngine` categories.
    static let domainOrder: [(id: String, titleZh: String)] = [
        ("career", "事業"),
        ("love", "感情"),
        ("energy", "體力"),
        ("mood", "心情"),
    ]

    /// Spec §3.3 naming kept for docs / QA (not rendered).
    static let specDomainTitlesZh: [String] = ["事業", "財運", "感情", "健康"]

    static let sectionTitleZh = "今日氣象"
    static let sectionTitleEn = "Today’s conditions"
    static let premiumSoftHintZh = "星命版可看完整氣象"
    static let premiumSoftHintEn = "Premium unlocks the full briefing"
    static let whySheetTitleZh = "為什麼"
    static let whySheetTitleEn = "Why"
}

/// Agency band for a domain score — weather, never destiny grades.
enum DailyWeatherBand: String, CaseIterable, Sendable, Equatable {
    /// Higher scores — conditions favor gentle forward motion.
    case open
    /// Mid-high — steady weather.
    case steady
    /// Mid-low — slow the pace.
    case ease
    /// Lower — rest / care for rhythm (never "danger").
    case rest

    /// Traditional Chinese agency chip (繁中 primary).
    var labelZh: String {
        switch self {
        case .open: return "今日可展開"
        case .steady: return "今日宜穩"
        case .ease: return "今日宜緩"
        case .rest: return "今日先照顧節奏"
        }
    }

    var labelEn: String {
        switch self {
        case .open: return "Open to move"
        case .steady: return "Steady day"
        case .ease: return "Ease the pace"
        case .rest: return "Tend your rhythm"
        }
    }

    /// Fill fraction for quiet ink/gold bar (0…1) — no casino spin.
    var barFill: Double {
        switch self {
        case .open: return 0.88
        case .steady: return 0.68
        case .ease: return 0.48
        case .rest: return 0.32
        }
    }

    static func from(score: Int) -> DailyWeatherBand {
        switch score {
        case 80...: return .open
        case 65..<80: return .steady
        case 55..<65: return .ease
        default: return .rest
        }
    }
}

/// One domain row for the Daily weather strip.
struct DailyWeatherMeter: Equatable, Identifiable, Sendable {
    let id: String
    let titleZh: String
    /// Underlying heuristic 0–100 (NS-73) — never shown as fate % in UI.
    let score: Int
    let band: DailyWeatherBand
    /// Short why-line from 日主 × 流日 guidance (NS-73 category line).
    let whyLine: String
    let isFocus: Bool
    /// Free tier may soft-hint Premium; focus domain is always readable.
    let isReadable: Bool

    /// VoiceOver: 「感情 · 今日宜緩」 — agency, never 「失敗」/「厄運」.
    var accessibilityLabelZh: String {
        "\(titleZh) · \(band.labelZh)"
    }

    var accessibilityLabelEn: String {
        "\(titleZh) · \(band.labelEn)"
    }
}

/// Maps engine focus tag + categories → weather meters (NS-88).
enum DailyWeatherScoreMapper {
    /// Copy / UI fragments banned on Daily score surfaces (NS-88 / NS-40 / NS-51).
    static let bannedFragments: [String] = [
        "大吉", "大凶", "兇", "厄運", "失敗", "危險", "倒霉",
        "再不看會", "不看就", "錯過就", "今天不看",
        "保證獲利", "必賺", "必虧", "治病", "癌症", "會死",
        "命運已定", "無解", "慘了",
    ]

    /// Focus-tag → domain id (engine `DailyGuidance.focus`).
    private static let focusDomainByTag: [String: String] = [
        // 感情 / relational pace
        "並肩": "love", "界線": "love", "共識": "love", "安頓": "love",
        "詢問": "love",
        // 體力 / body rhythm
        "回身": "energy", "安穩": "energy", "冷卻": "energy", "修整": "energy",
        "留白": "energy",
        // 心情 / inner weather
        "自持": "mood", "消化": "mood", "轉譯": "mood",
        // 事業 / work pace (default cluster)
        "內參": "career", "定位": "career", "表達": "career", "草稿": "career",
        "工具": "career", "交付": "career", "意圖": "career", "實驗": "career",
        "抉擇": "career", "度量": "career", "清點": "career", "收成": "career",
        "落地": "career", "拆解": "career", "站穩": "career", "秩序": "career",
        "可控": "career",
    ]

    /// Resolve which domain is today's focus from the engine focus tag.
    static func focusDomainID(focusTag: String, categories: [DailyGuidance.Category]) -> String {
        let trimmed = focusTag.trimmingCharacters(in: .whitespacesAndNewlines)
        if let mapped = focusDomainByTag[trimmed] {
            return mapped
        }
        // Fallback: prefer career if present, else first category.
        if categories.contains(where: { $0.id == "career" }) {
            return "career"
        }
        return categories.first?.id ?? "career"
    }

    /// Build meters for Daily — focus emphasized; free tier keeps focus readable.
    ///
    /// - Parameter focusOverrideID: Optional NS-130 day-bound user lens. When set
    ///   to a valid domain id, that meter becomes the primary focus (and the free
    ///   readable domain). Nil / invalid → engine focus from ``focusDomainID``.
    static func meters(
        from guidance: DailyGuidance,
        isPremium: Bool,
        focusOverrideID: String? = nil
    ) -> [DailyWeatherMeter] {
        let focusID = DailyFocusLens.effectiveDomainID(
            from: guidance,
            userOverrideID: focusOverrideID
        )
        let contextPrefix = whyContextPrefix(guidance)

        return guidance.categories.map { cat in
            let band = DailyWeatherBand.from(score: cat.score)
            let isFocus = cat.id == focusID
            let readable = isPremium || isFocus
            let rawWhy = cat.line.trimmingCharacters(in: .whitespacesAndNewlines)
            let why = sanitize(contextPrefix.isEmpty ? rawWhy : "\(contextPrefix)\(rawWhy)")
            return DailyWeatherMeter(
                id: cat.id,
                titleZh: cat.title,
                score: cat.score,
                band: band,
                whyLine: why,
                isFocus: isFocus,
                isReadable: readable
            )
        }
    }

    /// 「日主 × 流日」 crumb for why-sheet (reuse NS-73 fields).
    static func whyContextPrefix(_ guidance: DailyGuidance) -> String {
        guard let dm = guidance.dayMasterLabelZh,
              let day = guidance.dayPillarLabel else { return "" }
        return "\(dm) × 流日\(day) · "
    }

    /// True when text contains a banned fear / FOMO / medical-financial fragment.
    static func containsBannedFragment(_ text: String) -> Bool {
        bannedFragments.contains { text.contains($0) }
    }

    /// Strip banned fragments if they ever leak from upstream copy.
    static func sanitize(_ text: String) -> String {
        var result = text
        for fragment in bannedFragments where result.contains(fragment) {
            result = result.replacingOccurrences(of: fragment, with: "")
        }
        return result
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Free tier: exactly one readable domain (the focus); others soft-hint only.
    static func freeReadableCount(in meters: [DailyWeatherMeter]) -> Int {
        meters.filter(\.isReadable).count
    }
}
