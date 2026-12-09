import Foundation

/// Progressive jargon disclosure — 「白話先 · 想學再說」 (NS-134).
///
/// Explore glossary entries and chart/Daily 「這是什麼」 explain cards default to a
/// calm 白話 block. Optional 「想學再說」 expands *in place* into matching 術語 +
/// one-line mechanic — never an infinite article feed. Dual-system cards keep
/// 白話 first for both lenses, then optional 術語 per 八字 / 紫微.
enum ProgressiveExplain {
    /// Analytics — user expands 術語 on an explain card.
    static let expandEvent = "explain_expand"
    /// Analytics — time spent on the card (seconds, integer string).
    static let timeOnCardEvent = "explain_time_on_card"
    /// Analytics — returned to Explore within 24h after an expand.
    static let returnExplore24hEvent = "explain_return_explore_24h"

    /// Soft length budget for 白話 — ≤80 words (CJK characters count as one word).
    static let maxPlainWords = 80

    /// Soft length budget for one-line mechanic.
    static let maxMechanicChars = 48

    /// Forbidden fear / medical / financial / superstition-marketplace fragments.
    static let bannedFragments: [String] = [
        "大凶",
        "倒霉",
        "必病",
        "必死",
        "保證發財",
        "包治",
        "開運商品",
        "改命商品",
        "破財難免",
        "血光之災",
        "如果不買",
        "再不看會",
        "錯過就",
        "揭開命運",
        "命運已定",
        "治病",
        "會死",
        "保證獲利",
        "必賺",
        "升級解鎖",
        "訂閱才能",
        "FOMO",
        "streak",
        "XP",
    ]

    // MARK: - Mode / preference

    /// Disclosure depth — 白話 (plain) vs 術語 (terms).
    enum Mode: String, Equatable, Sendable, CaseIterable {
        case plain
        case terms

        var labelZh: String {
            switch self {
            case .plain: return "白話"
            case .terms: return "術語"
            }
        }

        var labelEn: String {
            switch self {
            case .plain: return "Plain"
            case .terms: return "Terms"
            }
        }
    }

    /// Chart system lens for dual-system term blocks.
    enum System: String, Equatable, Sendable {
        case bazi
        case ziwei
        case shared

        var labelZh: String {
            switch self {
            case .bazi: return "八字"
            case .ziwei: return "紫微"
            case .shared: return "雙盤"
            }
        }
    }

    /// Soft chrome copy (繁中 primary / EN secondary).
    enum SoftCopy {
        static let expandZh = "想學再說"
        static let expandEn = "Learn the terms"
        static let collapseZh = "先看白話"
        static let collapseEn = "Back to plain"
        static let placementPrefixZh = "在你的盤："
        static let placementPrefixEn = "On your chart: "
        static let glossaryLinkZh = "開命理學堂"
        static let glossaryLinkEn = "Open glossary"
        static let pathLinkZh = "走一小步"
        static let pathLinkEn = "Take a small step"
        static let mechanicLabelZh = "怎麼運作"
        static let mechanicLabelEn = "How it works"
        static let termsLabelZh = "術語"
        static let termsLabelEn = "Terms"
        static let dualPlainNoteZh = "兩邊都先用白話說清楚，術語可分開展開。"
        static let dualPlainNoteEn = "Plain language first for both lenses — terms expand separately."
    }

    // MARK: - Content

    /// One 術語 block (single system).
    struct TermDetail: Equatable, Sendable, Identifiable {
        let system: System
        /// Matching 術語 label — e.g. 「日主壬水」「命宮貪狼」.
        let termZh: String
        let termEn: String?
        /// One-line mechanic — not a textbook chapter.
        let mechanicZh: String
        let mechanicEn: String?
        /// 「在你的盤：…」 when natal placement is known.
        let placementZh: String?
        let placementEn: String?
        /// Fallback when placement missing — NS-47 glossary key.
        let glossaryKey: String?
        /// Fallback Explore path module (NS-68).
        let exploreModuleId: String?

        var id: String { "\(system.rawValue).\(termZh)" }

        var hasPlacement: Bool {
            !(placementZh ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        func term(language: AppPreferencesStore.Language) -> String {
            if language == .en, let termEn, !termEn.isEmpty { return termEn }
            return termZh
        }

        func mechanic(language: AppPreferencesStore.Language) -> String {
            if language == .en, let mechanicEn, !mechanicEn.isEmpty { return mechanicEn }
            return mechanicZh
        }

        func placement(language: AppPreferencesStore.Language) -> String? {
            if language == .en {
                if let placementEn, !placementEn.isEmpty { return placementEn }
            }
            guard let placementZh, !placementZh.isEmpty else { return nil }
            return placementZh
        }
    }

    /// Resolved explain card payload (single or dual-system).
    struct Content: Equatable, Sendable, Identifiable {
        let id: String
        let titleZh: String
        let titleEn: String?
        /// Always-visible 白話 summary (≤ ``maxPlainWords``).
        let plainZh: String
        let plainEn: String?
        /// Optional 術語 blocks — empty means expand shows generic fallback only.
        let termDetails: [TermDetail]
        /// Surface that opened this card (analytics).
        let surface: String

        var isDualSystem: Bool {
            let systems = Set(termDetails.map(\.system))
            return systems.contains(.bazi) && systems.contains(.ziwei)
        }

        func title(language: AppPreferencesStore.Language) -> String {
            if language == .en, let titleEn, !titleEn.isEmpty { return titleEn }
            return titleZh
        }

        func plain(language: AppPreferencesStore.Language) -> String {
            if language == .en, let plainEn, !plainEn.isEmpty { return plainEn }
            return plainZh
        }

        var plainWordCount: Int { wordCount(plainZh) }

        var isWithinPlainBudget: Bool { plainWordCount <= maxPlainWords }
    }

    // MARK: - Session preference (device-local, cold-open = 白話)

    /// Remembers last disclosure mode for subsequent cards **in this session**.
    ///
    /// Cold open always starts at ``Mode.plain`` — never force jargon. Mode is
    /// in-memory only (not persisted across launches).
    @MainActor
    final class DepthPreference: ObservableObject {
        static let shared = DepthPreference()

        /// Last mode chosen this session — drives subsequent cards’ initial expand.
        @Published private(set) var lastMode: Mode = .plain
        /// True after process start until first card interaction sets a mode.
        private(set) var isColdOpen: Bool = true

        /// Initial expand state for a newly presented card.
        ///
        /// Cold open → always collapsed (白話). After the user toggles once,
        /// subsequent cards follow ``lastMode``.
        var initialExpanded: Bool {
            if isColdOpen { return false }
            return lastMode == .terms
        }

        func record(_ mode: Mode) {
            lastMode = mode
            isColdOpen = false
        }

        /// Test / reset helper — restores cold-open semantics.
        func resetSession() {
            lastMode = .plain
            isColdOpen = true
        }
    }

    // MARK: - Word count / bans

    /// Count words: whitespace-separated for Latin; each CJK ideograph = 1 word.
    static func wordCount(_ text: String) -> Int {
        var count = 0
        var latinBuffer = ""
        func flushLatin() {
            let trimmed = latinBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                count += trimmed.split(whereSeparator: { $0.isWhitespace }).count
            }
            latinBuffer = ""
        }
        for ch in text {
            if ch.isWhitespace || ch.isNewline || "，。！？、；：「」『』（）()[]【】…—-".contains(ch) {
                flushLatin()
                continue
            }
            if ch.unicodeScalars.contains(where: { $0.value >= 0x4E00 && $0.value <= 0x9FFF }) {
                flushLatin()
                count += 1
            } else {
                latinBuffer.append(ch)
            }
        }
        flushLatin()
        return count
    }

    static func containsBannedFragment(_ text: String) -> Bool {
        bannedFragments.contains { text.contains($0) }
    }

    static func sanitize(_ text: String) -> String {
        var out = text
        for ban in bannedFragments where out.contains(ban) {
            out = out.replacingOccurrences(of: ban, with: "")
        }
        return out
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func clipPlain(_ text: String, maxWords: Int = maxPlainWords) -> String {
        let clean = sanitize(text)
        if wordCount(clean) <= maxWords { return clean }
        // Prefer sentence boundary when clipping.
        var acc = ""
        var words = 0
        for ch in clean {
            let next = acc + String(ch)
            let nextCount = wordCount(next)
            if nextCount > maxWords { break }
            acc = next
            words = nextCount
            if "。！？".contains(ch), words >= max(12, maxWords / 2) { break }
        }
        let trimmed = acc.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? String(clean.prefix(maxWords)) : trimmed
    }

    // MARK: - Builders

    /// Daily 「這是什麼」 chip → progressive content (NS-95 entry point).
    static func fromDailyTerm(_ explain: DailyTermExplain) -> Content {
        let plain = clipPlain(explain.explainZh)
        let plainEn = explain.explainEn.map { clipPlain($0) }
        let system: System = {
            if explain.glossaryKey.hasPrefix("bazi.") { return .bazi }
            if explain.glossaryKey.hasPrefix("ziwei.") { return .ziwei }
            return .shared
        }()
        let mechanic = oneLineMechanic(forGlossaryKey: explain.glossaryKey, title: explain.title)
        let placementZh: String?
        let placementEn: String?
        if let g = explain.groundingZh, !g.isEmpty {
            // NS-95 grounding may already start with 「在你盤上：」 — normalize to NS-134 prefix.
            let normalized: String = {
                if g.hasPrefix(SoftCopy.placementPrefixZh) { return g }
                if g.hasPrefix("在你盤上：") {
                    return SoftCopy.placementPrefixZh + String(g.dropFirst("在你盤上：".count))
                }
                return SoftCopy.placementPrefixZh + g
            }()
            placementZh = normalized
            let enSource = explain.groundingEn ?? g
            placementEn = enSource.hasPrefix(SoftCopy.placementPrefixEn)
                ? enSource
                : SoftCopy.placementPrefixEn + enSource.replacingOccurrences(of: "On your chart: ", with: "")
        } else {
            placementZh = nil
            placementEn = nil
        }
        let detail = TermDetail(
            system: system,
            termZh: explain.title,
            termEn: explain.title,
            mechanicZh: mechanic.zh,
            mechanicEn: mechanic.en,
            placementZh: placementZh,
            placementEn: placementEn,
            glossaryKey: explain.glossaryKey,
            exploreModuleId: explain.exploreModuleId
        )
        return Content(
            id: "daily.\(explain.glossaryKey)",
            titleZh: explain.title,
            titleEn: explain.title,
            plainZh: plain,
            plainEn: plainEn,
            termDetails: [detail],
            surface: "daily_term"
        )
    }

    /// Glossary entry → progressive content (NS-47 entry point).
    static func fromGlossary(
        key: String,
        titleZh: String,
        bodyPlain: String,
        systemHint: String?,
        placementZh: String? = nil,
        exploreModuleId: String? = nil
    ) -> Content {
        let plain = clipPlain(firstParagraph(of: bodyPlain))
        let system: System = {
            switch systemHint {
            case "bazi": return .bazi
            case "ziwei": return .ziwei
            default:
                if key.hasPrefix("bazi.") { return .bazi }
                if key.hasPrefix("ziwei.") { return .ziwei }
                return .shared
            }
        }()
        let mechanic = oneLineMechanic(forGlossaryKey: key, title: titleZh)
        let placed: String? = {
            guard let placementZh, !placementZh.isEmpty else { return nil }
            if placementZh.hasPrefix(SoftCopy.placementPrefixZh) { return placementZh }
            return SoftCopy.placementPrefixZh + placementZh
        }()
        let detail = TermDetail(
            system: system,
            termZh: titleZh,
            termEn: nil,
            mechanicZh: mechanic.zh,
            mechanicEn: mechanic.en,
            placementZh: placed,
            placementEn: nil,
            glossaryKey: key,
            exploreModuleId: exploreModuleId
        )
        return Content(
            id: "glossary.\(key)",
            titleZh: titleZh,
            titleEn: nil,
            plainZh: plain,
            plainEn: nil,
            termDetails: [detail],
            surface: "glossary"
        )
    }

    /// Chart tap interpretation → progressive content (NS-38 entry point).
    static func fromChartInterpretation(
        target: String,
        starNameZh: String?,
        palaceNameZh: String,
        plainZh: String,
        plainEn: String?,
        brightnessZh: String? = nil,
        sihuaKindZh: String? = nil
    ) -> Content {
        let plain = clipPlain(plainZh)
        let plainEnClipped = plainEn.map { clipPlain($0) }
        var details: [TermDetail] = []

        // Dual lens when both star + palace are present — 白話 already covers both;
        // 術語 expand separately for 紫微 star and palace (八字 partner omitted here
        // unless caller adds a second detail via ``dualChartContent``).
        if let star = starNameZh, !star.isEmpty {
            let mechanic = oneLineMechanic(forGlossaryKey: "ziwei.star.\(star)", title: star)
            let placement = SoftCopy.placementPrefixZh + "\(star)在\(palaceNameZh)"
                + (brightnessZh.map { " · 亮度\($0)" } ?? "")
                + (sihuaKindZh.map { " · \($0)" } ?? "")
            details.append(
                TermDetail(
                    system: .ziwei,
                    termZh: star,
                    termEn: star,
                    mechanicZh: mechanic.zh,
                    mechanicEn: mechanic.en,
                    placementZh: placement,
                    placementEn: SoftCopy.placementPrefixEn + "\(star) in \(palaceNameZh)",
                    glossaryKey: "ziwei.star.\(star)",
                    exploreModuleId: "major_stars"
                )
            )
        }
        let palaceMechanic = oneLineMechanic(forGlossaryKey: "ziwei.palace.\(palaceNameZh)", title: palaceNameZh)
        details.append(
            TermDetail(
                system: .ziwei,
                termZh: palaceNameZh,
                termEn: palaceNameZh,
                mechanicZh: palaceMechanic.zh,
                mechanicEn: palaceMechanic.en,
                placementZh: SoftCopy.placementPrefixZh + palaceNameZh,
                placementEn: SoftCopy.placementPrefixEn + palaceNameZh,
                glossaryKey: "ziwei.palace.\(palaceNameZh)",
                exploreModuleId: "palace_roles"
            )
        )

        // Dual-system sample: when day-master style title is embedded, add 八字 block.
        // Callers that know 日主 can use ``withBaziLens``.
        let title = starNameZh.map { "\($0) · \(palaceNameZh)" } ?? palaceNameZh
        return Content(
            id: "chart.\(target).\(title)",
            titleZh: title,
            titleEn: title,
            plainZh: plain,
            plainEn: plainEnClipped,
            termDetails: details,
            surface: "chart_tap"
        )
    }

    /// Attach a separate 八字 術語 block for dual-system cards.
    static func withBaziLens(
        _ content: Content,
        dayMasterZh: String,
        mechanicZh: String? = nil,
        placementZh: String? = nil
    ) -> Content {
        let mechanic = mechanicZh ?? oneLineMechanic(forGlossaryKey: "bazi.day_master", title: dayMasterZh).zh
        let placement: String? = {
            guard let placementZh, !placementZh.isEmpty else {
                return SoftCopy.placementPrefixZh + "日主\(dayMasterZh)"
            }
            if placementZh.hasPrefix(SoftCopy.placementPrefixZh) { return placementZh }
            return SoftCopy.placementPrefixZh + placementZh
        }()
        var details = content.termDetails.filter { $0.system != .bazi }
        details.insert(
            TermDetail(
                system: .bazi,
                termZh: "日主\(dayMasterZh)",
                termEn: "Day Master \(dayMasterZh)",
                mechanicZh: clipPlain(mechanic, maxWords: maxMechanicChars),
                mechanicEn: "Day Master sets the chart’s elemental voice.",
                placementZh: placement,
                placementEn: SoftCopy.placementPrefixEn + "Day Master \(dayMasterZh)",
                glossaryKey: "bazi.day_master",
                exploreModuleId: "day_master_wuxing"
            ),
            at: 0
        )
        return Content(
            id: content.id,
            titleZh: content.titleZh,
            titleEn: content.titleEn,
            plainZh: content.plainZh,
            plainEn: content.plainEn,
            termDetails: details,
            surface: content.surface
        )
    }

    // MARK: - Internals

    private static func firstParagraph(of body: String) -> String {
        let parts = body
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return parts.first ?? body
    }

    private static func oneLineMechanic(forGlossaryKey key: String, title: String) -> (zh: String, en: String) {
        if key.contains("sihua") || title.contains("化") {
            return (
                "四化是飛星疊加：改變宮位「怎麼動」，不是判決。",
                "Sihua overlays motion on a palace — tempo, not verdict."
            )
        }
        if key.contains("palace") || title.hasSuffix("宮") {
            return (
                "宮位標出生活領域；主星描述那一域的質地。",
                "A palace marks a life domain; stars describe its texture."
            )
        }
        if key.contains("star") || key.contains("ziwei.star") {
            return (
                "主星像性格底色：先認識運作方式，再談外境。",
                "A major star is a temperament tone — meet how you operate first."
            )
        }
        if key.contains("day_master") || key.contains("日主") || title.contains("日主") {
            return (
                "日主是八字的「我」：看五行節奏，不是吉凶標籤。",
                "Day Master is the BaZi self-voice — elemental tempo, not a luck stamp."
            )
        }
        if key.contains("shishen") || title.contains("十神") {
            return (
                "十神描述日主與其他干支的關係角色。",
                "The Ten Gods name relational roles around the Day Master."
            )
        }
        return (
            "術語標出座標；白話先說今天怎麼用。",
            "Terms name the map; plain language says how to use it today."
        )
    }
}
