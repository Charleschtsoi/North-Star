import Foundation

/// Copy + presentation constants for Daily 宜忌 → agency options (NS-89).
///
/// Product Spec §3.3 lists 宜忌; offline brief ships `doList` / `dontList`.
/// Surface uses 「今日可選」+「今日緩一緩」 — never 大吉/大凶 doom chrome.
enum DailyAgencyOptionCopyBank {
    static let chooseColumnTitleZh = "今日可選"
    static let chooseColumnTitleEn = "Today’s options"
    static let easeColumnTitleZh = "今日緩一緩"
    static let easeColumnTitleEn = "Ease today"
    static let whySheetTitleZh = "為什麼"
    static let whySheetTitleEn = "Why"
    static let emptyColumnHintZh = "今天先空著也沒關係"
    static let emptyColumnHintEn = "Empty is fine today"
    /// Hard cap per column — never a long 黃曆 dump on Daily.
    static let maxItemsPerColumn = 2
}

/// Column kind for the unified agency list (NS-89).
///
/// Internal engine fields stay `doList` / `dontList`; UI never shows dual
/// 八字 vs 紫微 宜忌 walls — one merged agency surface only.
enum DailyAgencyColumn: String, CaseIterable, Sendable, Equatable {
    /// Maps from guidance `doList` (宜).
    case choose
    /// Maps from guidance `dontList` (忌) — pacing, not prohibition.
    case ease

    var titleZh: String {
        switch self {
        case .choose: return DailyAgencyOptionCopyBank.chooseColumnTitleZh
        case .ease: return DailyAgencyOptionCopyBank.easeColumnTitleZh
        }
    }

    var titleEn: String {
        switch self {
        case .choose: return DailyAgencyOptionCopyBank.chooseColumnTitleEn
        case .ease: return DailyAgencyOptionCopyBank.easeColumnTitleEn
        }
    }

    var accessibilityTitleZh: String { titleZh }
}

/// One short verb-phrase row on Daily agency options (NS-89).
struct DailyAgencyOptionItem: Equatable, Identifiable, Sendable {
    let id: String
    let column: DailyAgencyColumn
    /// Short modern verb phrase (繁中), e.g. 「先寫下再說」.
    let phraseZh: String
    /// One why-line from 日主 × 流日 (NS-73); calm, never fear amplify.
    let whyLine: String

    var accessibilityLabelZh: String {
        "\(column.titleZh) · \(phraseZh)"
    }
}

/// Maps `DailyGuidance` do/dont lists → capped agency columns (NS-89).
enum DailyAgencyOptionMapper {
    /// Copy / UI fragments banned on Daily 宜忌 agency surface (NS-89 / NS-40 / NS-51).
    static let bannedFragments: [String] = [
        "大吉", "大凶", "兇", "厄運", "失敗", "危險", "倒霉",
        "再不看會", "不看就", "錯過就", "今天不看",
        "保證獲利", "必賺", "必虧", "治病", "手術必", "癌症", "會死",
        "命運已定", "無解", "慘了",
        "分手最後通牒", "不結婚就", "離婚警告",
        "買開運", "改運商品",
    ]

    /// Build capped choose + ease items from guidance (unified list; free tier both columns).
    ///
    /// - Parameter preferDomainID: Optional NS-130 focus lens. When soft keyword
    ///   tags match that domain, prefer those phrases first within each column;
    ///   otherwise keep NS-89 source order.
    static func items(
        from guidance: DailyGuidance,
        preferDomainID: String? = nil
    ) -> (choose: [DailyAgencyOptionItem], ease: [DailyAgencyOptionItem]) {
        let why = whyLine(from: guidance)
        let chooseSource = preferDomainOrder(guidance.doList, preferDomainID: preferDomainID)
        let easeSource = preferDomainOrder(guidance.dontList, preferDomainID: preferDomainID)
        let choose = capped(chooseSource, column: .choose, why: why)
        let ease = capped(easeSource, column: .ease, why: why)
        return (choose, ease)
    }

    /// Soft reorder: phrases tagged for `preferDomainID` float first; others keep relative order.
    static func preferDomainOrder(
        _ phrases: [String],
        preferDomainID: String?
    ) -> [String] {
        guard let preferDomainID,
              DailyFocusLens.isValidDomainID(preferDomainID) else {
            return phrases
        }
        var preferred: [String] = []
        var rest: [String] = []
        for phrase in phrases {
            if DailyFocusLens.softDomainID(forPhrase: phrase) == preferDomainID {
                preferred.append(phrase)
            } else {
                rest.append(phrase)
            }
        }
        return preferred + rest
    }

    /// Flatten for tests / analytics — choose then ease, each already capped.
    static func allItems(from guidance: DailyGuidance) -> [DailyAgencyOptionItem] {
        let pair = items(from: guidance)
        return pair.choose + pair.ease
    }

    /// Deterministic prefix trim to `maxItemsPerColumn`; empty source → empty column.
    static func capped(
        _ phrases: [String],
        column: DailyAgencyColumn,
        why: String
    ) -> [DailyAgencyOptionItem] {
        let cleaned = phrases
            .map { sanitize($0) }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let limited = Array(cleaned.prefix(DailyAgencyOptionCopyBank.maxItemsPerColumn))
        return limited.enumerated().map { index, phrase in
            DailyAgencyOptionItem(
                id: "\(column.rawValue)-\(index)",
                column: column,
                phraseZh: phrase,
                whyLine: why
            )
        }
    }

    /// 「日主 × 流日」 why-line — reuse NS-73 fields / body (no fear amplify).
    static func whyLine(from guidance: DailyGuidance) -> String {
        let prefix = DailyWeatherScoreMapper.whyContextPrefix(guidance)
        let body = guidance.body.trimmingCharacters(in: .whitespacesAndNewlines)
        let raw: String
        if body.isEmpty {
            raw = prefix.isEmpty ? guidance.headline : "\(prefix)\(guidance.headline)"
        } else {
            raw = prefix.isEmpty ? body : "\(prefix)\(body)"
        }
        return sanitize(raw)
    }

    static func containsBannedFragment(_ text: String) -> Bool {
        bannedFragments.contains { text.contains($0) }
    }

    static func sanitize(_ text: String) -> String {
        var result = text
        for fragment in bannedFragments where result.contains(fragment) {
            result = result.replacingOccurrences(of: fragment, with: "")
        }
        return result
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Widget / glance crumb — agency framing, not 「宜」 doom headline.
    static func widgetHeadline(from guidance: DailyGuidance) -> String? {
        let pair = items(from: guidance)
        guard let first = pair.choose.first else { return nil }
        return "\(DailyAgencyOptionCopyBank.chooseColumnTitleZh) · \(first.phraseZh)"
    }
}
