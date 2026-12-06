import Foundation

/// Phase-1 soft share of 「今日一句」 — system share / copy text only (NS-103).
///
/// Builds a calm, finite pasteboard / activity payload from the same lead
/// sentence as NS-99 / NS-101. **IG Stories layout + branded image cards remain
/// NS-46 only** — this module must not grow Stories templates, PNG renderers,
/// or S3 share-card URLs.
enum DailySoftShare {
    /// Analytics — user taps the soft-share affordance (opens system sheet).
    static let tapEvent = "daily_soft_share_tap"
    /// Analytics — user copies 「今日一句」 to clipboard.
    static let copyEvent = "daily_soft_share_copy"
    /// Analytics — system share sheet completed (activity finished / dismissed after share).
    static let completeEvent = "daily_soft_share_complete"

    /// Soft length budget for the optional supporting line (~1 short 繁中 clause).
    static let maxSupportChars = 36

    /// Forbidden fragments in shared text (Spec §4.2 + NS-51 wellness).
    static let bannedFragments: [String] = [
        "大凶",
        "你再不",
        "再不看會",
        "不看就",
        "錯過就",
        "FOMO",
        "unlock",
        "升級",
        "訂閱才能",
        "paywall",
        "premium",
        "beichen.app/premium",
        "northstar.app/pay",
        "保證獲利",
        "必賺",
        "治病",
        "會死",
        "算命師預約",
        "marketplace",
        "streak",
        "斷簽",
    ]

    /// Explicit product handoff — do not implement Stories cards here.
    static let storiesHandoffNote = """
    NS-103 soft share = plain text via UIActivityViewController / UIPasteboard only.
    IG Stories delivery (9:16 + share sheet) = NS-46 (ShareCardService / ShareCardPreviewButton).
    Stories composition ethics (sentence-first / meter-off) = NS-131 (DailyShareComposition).
    """

    // MARK: - Types

    /// Resolved soft-share payload (same contract for share sheet + copy).
    struct Payload: Equatable, Sendable {
        /// Optional quiet identity (日主 · 命宮), never birth PII.
        let identityLine: String?
        /// One guidance sentence — the 「今日一句」 lead.
        let guidanceSentence: String
        /// Optional ≤1 short supporting line.
        let supportingLine: String?
        /// Final paste / activity text.
        let text: String

        var isEmpty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    enum SoftCopy {
        static let shareLabelZh = "分享今日一句"
        static let shareLabelEn = "Share today’s line"
        static let copyLabelZh = "複製"
        static let copyLabelEn = "Copy"
        static let copiedHintZh = "已複製"
        static let copiedHintEn = "Copied"
        static let sectionTitleZh = "分享今日一句"
        static let sectionTitleEn = "Share today’s line"
        static let hintZh = "可選 · 只帶一句，不含分數與出生資料"
        static let hintEn = "Optional · one line only — no scores or birth data"
        /// Never show punitive empty-state chrome.
        static let noGuiltFragments: [String] = [
            "你還沒分享",
            "尚未分享",
            "分享才能解鎖",
            "share to unlock",
            "you haven’t shared",
        ]
    }

    // MARK: - Resolve

    /// Build the soft-share payload from Daily lead fields (no new engine).
    ///
    /// - Parameters:
    ///   - headline: NS-99 / NS-101 「今日一句」 lead sentence.
    ///   - body: Optional body used only for one short supporting clause.
    ///   - identityLine: Optional 日主·命宮 (or dual summary) — never lat/lng / birth date.
    ///   - language: Primary copy language for support truncation fallback.
    static func resolve(
        headline: String,
        body: String = "",
        identityLine: String? = nil,
        language: AppPreferencesStore.Language = .zhHant
    ) -> Payload? {
        let lead = sanitize(headline)
        guard !lead.isEmpty else { return nil }

        let identity = sanitizeOptionalIdentity(identityLine)
        let support: String? = {
            let raw = MorningLead.supportingClause(
                from: body,
                language: language,
                maxChars: maxSupportChars
            )
            let cleaned = sanitize(raw)
            // Skip generic fallbacks that add no shareable signal.
            if cleaned == MorningLead.SoftCopy.supportFallbackZh
                || cleaned == MorningLead.SoftCopy.supportFallbackEn {
                return nil
            }
            return cleaned.isEmpty ? nil : cleaned
        }()

        var lines: [String] = []
        if let identity, !identity.isEmpty {
            lines.append(identity)
        }
        lines.append(lead)
        if let support, !support.isEmpty, support != lead {
            lines.append(support)
        }
        let text = lines.joined(separator: "\n")
        guard !containsBannedFragment(text) else { return nil }
        // Hard exclude meter / 宜忌 / paywall chrome from the *assembled* payload.
        guard !containsExcludedDump(text) else { return nil }

        return Payload(
            identityLine: identity,
            guidanceSentence: lead,
            supportingLine: support,
            text: text
        )
    }

    /// Same text contract for clipboard and system share sheet.
    static func shareItems(from payload: Payload) -> [Any] {
        [payload.text]
    }

    // MARK: - Sanitizers

    static func sanitize(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if containsBannedFragment(trimmed) { return "" }
        return trimmed
    }

    static func sanitizeOptionalIdentity(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        // Never embed birth PII keys even if a caller passes them by mistake.
        let lower = trimmed.lowercased()
        for key in ["birth", "latitude", "longitude", "lat=", "lng=", "生日", "出生"] {
            if lower.contains(key) { return nil }
        }
        if containsBannedFragment(trimmed) { return nil }
        return trimmed
    }

    static func containsBannedFragment(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedFragments.contains { frag in
            lower.contains(frag.lowercased())
        }
    }

    /// Payload must never dump score grids, long 宜忌 lists, provenance, or Premium URLs.
    static func containsExcludedDump(_ text: String) -> Bool {
        let dumpHeaders = [
            "今日可選",
            "今日緩一緩",
            "何以如此",
            "beichen.app/premium",
            "northstar.app/pay",
            "/paywall",
            "升級星命",
        ]
        if dumpHeaders.contains(where: { text.contains($0) }) { return true }
        // Full meter grid dump (all four weather labels together).
        if text.contains("事業"), text.contains("感情"), text.contains("體力"), text.contains("心情") {
            return true
        }
        return false
    }

    /// Soft share UI must never guilt the user for not sharing.
    static func containsGuiltChrome(_ text: String) -> Bool {
        let lower = text.lowercased()
        return SoftCopy.noGuiltFragments.contains { frag in
            lower.contains(frag.lowercased())
        }
    }
}
