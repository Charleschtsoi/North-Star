import Foundation

/// Dual-system 「何以如此」 provenance for Daily lead guidance (NS-102).
///
/// Explains *why this line today* with at most two short grounding lines —
/// one 八字 (日主 × 流日干支) and one 紫微 (命宮 / 流日 palace cue) — reused from
/// existing NS-73/74/32 payload fields. No new engine. Missing fields hide that
/// line; never invent astrology claims.
enum DailyProvenance {
    /// Analytics — user expands 「何以如此」 (outside `coreFunnel`).
    static let openEvent = "daily_provenance_open"
    /// Analytics — 八字 grounding line became visible.
    static let baziViewEvent = "daily_provenance_bazi_view"
    /// Analytics — 紫微 grounding line became visible.
    static let ziweiViewEvent = "daily_provenance_ziwei_view"

    /// Hard cap — exactly two grounding lines max (八字 + 紫微).
    static let maxLines = 2

    /// Soft length budget per line (~1–2 short 繁中 sentences).
    static let maxCharsPerLine = 72

    /// Forbidden control / body fragments (Spec §4.2 + NS-51 wellness).
    static let bannedFragments: [String] = [
        "大凶",
        "揭開命運",
        "再不看會",
        "不看就",
        "錯過就",
        "unlock",
        "升級",
        "訂閱才能",
        "paywall",
        "保證獲利",
        "必賺",
        "治病",
        "會死",
        "命運已定",
        "無解",
        "FOMO",
        "streak",
    ]

    // MARK: - Types

    enum System: String, Equatable, Sendable {
        case bazi
        case ziwei
    }

    /// One grounding line — plain language, never a jargon grid.
    struct Line: Equatable, Identifiable, Sendable {
        let system: System
        let text: String

        var id: String { system.rawValue }

        var labelZh: String {
            switch system {
            case .bazi: return "八字"
            case .ziwei: return "紫微"
            }
        }

        var labelEn: String {
            switch system {
            case .bazi: return "BaZi"
            case .ziwei: return "Zi Wei"
            }
        }
    }

    /// Resolved provenance content for the disclosure control.
    struct Content: Equatable, Sendable {
        /// 0…2 lines; empty → hide the whole control.
        let lines: [Line]

        var isEmpty: Bool { lines.isEmpty }
        var hasBazi: Bool { lines.contains { $0.system == .bazi } }
        var hasZiwei: Bool { lines.contains { $0.system == .ziwei } }
    }

    // MARK: - Soft copy

    enum SoftCopy {
        static let controlZh = "何以如此"
        static let controlEn = "Why this"
        static let collapseZh = "收起依據"
        static let collapseEn = "Hide why"
        /// Secondary hop — optional, never primary CTA.
        static let chartHopZh = "在命盤上看"
        static let chartHopEn = "See on chart"
        static let freeReadableNoteZh = "免費可讀"
        static let freeReadableNoteEn = "Free to read"
    }

    // MARK: - Resolve

    /// Build ≤2 grounding lines from existing daily fields (no new engine).
    ///
    /// - Parameters:
    ///   - guidance: NS-73/74 daily payload (日主 / 流日干支 / 十神).
    ///   - ziweiPalaceCue: Short 紫微 流日 / palace clause from Daily shell (NS-32/99).
    ///   - language: 繁中 primary; English secondary.
    static func resolve(
        guidance: DailyGuidance,
        ziweiPalaceCue: String?,
        language: AppPreferencesStore.Language = .zhHant
    ) -> Content {
        var lines: [Line] = []
        if let bazi = baziLine(from: guidance, language: language) {
            lines.append(bazi)
        }
        if let ziwei = ziweiLine(from: ziweiPalaceCue, language: language) {
            lines.append(ziwei)
        }
        return Content(lines: Array(lines.prefix(maxLines)))
    }

    /// 日主 × today’s 干支 interaction in plain language (1–2 short sentences).
    static func baziLine(
        from guidance: DailyGuidance,
        language: AppPreferencesStore.Language
    ) -> Line? {
        guard let dm = guidance.dayMasterLabelZh?.nilIfEmpty,
              let pillar = guidance.dayPillarLabel?.nilIfEmpty else {
            return nil
        }
        let god = guidance.tenGodZh?.nilIfEmpty
        let raw: String
        if language == .en {
            if let god {
                raw = "Day Master \(dm) meets today’s stem-branch \(pillar). Ten-god cue: \(god) — choose one small move, not a verdict."
            } else {
                raw = "Day Master \(dm) meets today’s stem-branch \(pillar). These are today’s BaZi conditions — not a fate sentence."
            }
        } else {
            if let god {
                raw = "日主\(dm) × 今日干支\(pillar)。十神見\(god)——把力氣放在可選的一步，而不是催自己。"
            } else {
                raw = "日主\(dm) × 今日干支\(pillar)。這是你今日節奏的八字條件，不是判決。"
            }
        }
        let text = clamp(sanitize(raw), maxChars: maxCharsPerLine)
        guard !text.isEmpty else { return nil }
        return Line(system: .bazi, text: text)
    }

    /// 命宮 / 流日 palace cue in plain language — hide when cue missing.
    static func ziweiLine(
        from palaceCue: String?,
        language: AppPreferencesStore.Language
    ) -> Line? {
        guard let cue = palaceCue?.nilIfEmpty else { return nil }
        let raw: String
        if language == .en {
            raw = "\(cue). A palace cue for today’s Zi Wei transit — a room of life, not a good/bad score."
        } else {
            raw = "\(cue)。這是今日紫微落點的提示——人生房間的節奏，不是好壞分數。"
        }
        let text = clamp(sanitize(raw), maxChars: maxCharsPerLine)
        guard !text.isEmpty else { return nil }
        return Line(system: .ziwei, text: text)
    }

    /// True when text contains a banned fear / FOMO / upsell fragment.
    static func containsBannedFragment(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedFragments.contains { frag in
            lower.contains(frag.lowercased())
        }
    }

    /// Strip banned fragments if they ever leak from upstream copy.
    static func sanitize(_ text: String) -> String {
        var result = text
        for fragment in bannedFragments where result.localizedCaseInsensitiveContains(fragment) {
            result = result.replacingOccurrences(
                of: fragment,
                with: "",
                options: [.caseInsensitive, .diacriticInsensitive]
            )
        }
        return result
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Control label must stay calm — never fear cliffhangers.
    static func isCalmControlLabel(_ label: String) -> Bool {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if trimmed.contains("揭開命運") { return false }
        return !containsBannedFragment(trimmed)
    }

    private static func clamp(_ text: String, maxChars: Int) -> String {
        guard text.count > maxChars else { return text }
        let idx = text.index(text.startIndex, offsetBy: maxChars)
        return String(text[..<idx]).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}

private extension String {
    var nilIfEmpty: String? {
        let t = trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}
