import Foundation

/// Daily 「兩種天氣」 dual-lens when 八字×紫微 soft-diverge (NS-117).
///
/// Payload-driven from the existing daily merge — **no new engine math**.
/// Absent / `none` → hide chrome. `soft` with two lens lines + one bridge → calm
/// dual weather note (agency language, never “which fate is correct?”).
enum DailySoftDivergence {
    /// Analytics — soft-divergence block painted (outside `coreFunnel`).
    static let shownEvent = "daily_divergence_shown"
    /// Analytics — user focuses the 八字 lens line.
    static let baziFocusEvent = "daily_divergence_bazi_focus"
    /// Analytics — user focuses the 紫微 lens line.
    static let ziweiFocusEvent = "daily_divergence_ziwei_focus"
    /// Analytics — optional one-hop to 命盤 (or provenance).
    static let chartHandoffEvent = "daily_divergence_chart_handoff"

    /// Soft length budget per lens (~1–2 short 繁中 sentences).
    static let maxCharsPerLens = 72
    /// Bridge ≤1 short sentence.
    static let maxCharsBridge = 40

    /// Forbidden control / body fragments (Spec §4.2 + NS-51 + NS-117 ban list).
    static let bannedFragments: [String] = [
        "互相矛盾所以不准",
        "pick the true fate",
        "true fate",
        "大凶",
        "unlock the hidden conflict",
        "hidden conflict",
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
        "紅警報",
        "red-alert",
        "red alert",
    ]

    // MARK: - Types

    /// Divergence state from daily merge payload.
    enum State: String, Equatable, Sendable {
        case none
        case soft
    }

    enum System: String, Equatable, Sendable {
        case bazi
        case ziwei
    }

    /// Raw fragment on the daily payload (`divergence` + optional lenses).
    ///
    /// When `divergence` is absent or unrecognized → treat as ``none``.
    struct Payload: Equatable, Sendable {
        /// `soft` | `none` (case-insensitive). Nil → none.
        let divergence: String?
        let baziLens: String?
        let ziweiLens: String?
        let bridge: String?

        /// Explicit aligned day — never shows 「兩種天氣」 chrome.
        static let none = Payload(
            divergence: "none",
            baziLens: nil,
            ziweiLens: nil,
            bridge: nil
        )

        /// QA / fixture soft day (agency copy; no fear language).
        static let fixtureSoft = Payload(
            divergence: "soft",
            baziLens: "八字流日偏催你快一點表態——把力氣留給可選的一步就好。",
            ziweiLens: "紫微流日落點偏慢半拍——先安頓節奏，再決定要不要回應。",
            bridge: "兩張地圖，同一個今天；你選步速就好。"
        )
    }

    /// Resolved dual-lens content ready for UI.
    struct Content: Equatable, Sendable {
        let baziLens: String
        let ziweiLens: String
        let bridge: String

        var isEmpty: Bool {
            baziLens.isEmpty || ziweiLens.isEmpty || bridge.isEmpty
        }
    }

    // MARK: - Soft copy

    enum SoftCopy {
        static let labelZh = "兩種天氣"
        static let labelEn = "Two weathers"
        static let baziLabelZh = "八字"
        static let baziLabelEn = "BaZi"
        static let ziweiLabelZh = "紫微"
        static let ziweiLabelEn = "Zi Wei"
        static let freeReadableNoteZh = "免費可讀"
        static let freeReadableNoteEn = "Free to read"
        /// Optional secondary — one hop to 命盤 (never primary CTA).
        static let chartHopZh = "在命盤上看"
        static let chartHopEn = "See on chart"
        /// Optional secondary — one hop to NS-102 「何以如此」.
        static let provenanceHopZh = "何以如此"
        static let provenanceHopEn = "Why this"
    }

    // MARK: - Resolve

    /// Map payload → content. Returns `nil` when state is none or lenses incomplete.
    ///
    /// - Parameter payload: Optional daily-merge fragment. Nil / absent flag → none.
    static func resolve(payload: Payload?) -> Content? {
        guard let payload else { return nil }
        let state = parseState(payload.divergence)
        guard state == .soft else { return nil }

        let bazi = clamp(sanitize(payload.baziLens ?? ""), maxChars: maxCharsPerLens)
        let ziwei = clamp(sanitize(payload.ziweiLens ?? ""), maxChars: maxCharsPerLens)
        let bridge = clamp(sanitize(payload.bridge ?? ""), maxChars: maxCharsBridge)
        guard !bazi.isEmpty, !ziwei.isEmpty, !bridge.isEmpty else { return nil }
        // Incomplete soft payloads must not paint empty chrome.
        let content = Content(baziLens: bazi, ziweiLens: ziwei, bridge: bridge)
        return content.isEmpty ? nil : content
    }

    /// Normalize raw divergence string → ``State`` (absent / unknown → none).
    static func parseState(_ raw: String?) -> State {
        guard let raw else { return .none }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if trimmed.isEmpty { return .none }
        return State(rawValue: trimmed) ?? .none
    }

    /// True when text contains a banned fear / FOMO / conflict-drama fragment.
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

    /// Label must stay calm — never conflict red-alert or fate-pick framing.
    static func isCalmLabel(_ label: String) -> Bool {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if trimmed.contains("大凶") { return false }
        if trimmed.localizedCaseInsensitiveContains("true fate") { return false }
        return !containsBannedFragment(trimmed)
    }

    private static func clamp(_ text: String, maxChars: Int) -> String {
        guard text.count > maxChars else { return text }
        let idx = text.index(text.startIndex, offsetBy: maxChars)
        return String(text[..<idx]).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}
