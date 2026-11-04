import Foundation

/// First-viewport 「今日一句」 skim hierarchy for unread Daily (NS-99).
///
/// Owns calm morning information architecture: identity lives above this model
/// (NS-63); scores (NS-88) and 宜忌 (NS-89) stay below the fold. Dual peek is a
/// quiet inline curiosity — not a Chart-tab replacement.
enum MorningLead {
    /// Analytics — first unread skim paint (outside `coreFunnel`).
    static let firstViewportEvent = "daily_first_viewport_impression"
    /// Analytics — 「八字 · 紫微」 peek tap.
    static let dualPeekEvent = "dual_peek_tap"
    /// Analytics — ms from Daily appear until lead text is non-empty.
    static let timeToGuidanceEvent = "time_to_first_guidance_ms"

    /// Approx. first-fold height budget on default phones (logical points).
    /// Scores / 宜忌 / long depth must start below this band.
    static let firstFoldMaxHeight: CGFloat = 520

    /// Forbidden hero / lead fragments (Spec §4.2 + NS-51 wellness).
    static let bannedLeadFragments: [String] = [
        "大凶",
        "大吉大利",
        "必做",
        "unlock",
        "升級",
        "訂閱才能",
        "paywall",
        "streak",
        "斷簽",
        "FOMO",
        "死",
        "病重",
        "破產",
    ]

    // MARK: - Resolve

    /// Build skim content from existing daily payload fields (no new engine).
    static func resolve(
        guidance: DailyGuidance,
        ziweiClause: String?,
        language: AppPreferencesStore.Language = .zhHant
    ) -> Content {
        let lead = sanitizeLead(guidance.headline)
        let support = supportingClause(from: guidance.body, language: language)
        let bazi = baziPeekClause(from: guidance, language: language)
        let ziwei = ziweiPeekClause(ziweiClause, language: language)
        let dualAware = isDualAware(lead: lead, bazi: bazi, ziwei: ziwei)
        return Content(
            lead: lead,
            supporting: support,
            baziClause: bazi,
            ziweiClause: ziwei,
            isDualAware: dualAware,
            isSkeleton: lead.isEmpty
        )
    }

    /// One-line supporting clause from body (≤1 visual line / ~36 繁中 chars).
    static func supportingClause(
        from body: String,
        language: AppPreferencesStore.Language,
        maxChars: Int = 36
    ) -> String {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return language == .en ? SoftCopy.supportFallbackEn : SoftCopy.supportFallbackZh
        }
        // Prefer first sentence break.
        let breakers: CharacterSet = CharacterSet(charactersIn: "。.!！？?\n")
        if let idx = trimmed.unicodeScalars.firstIndex(where: { breakers.contains($0) }) {
            let end = trimmed.index(idx, offsetBy: 1, limitedBy: trimmed.endIndex) ?? trimmed.endIndex
            let sentence = String(trimmed[..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !sentence.isEmpty {
                return truncate(sentence, maxChars: maxChars)
            }
        }
        return truncate(trimmed, maxChars: maxChars)
    }

    /// 八字 peek — day master × ten-god / pillar from existing guidance fields.
    static func baziPeekClause(
        from guidance: DailyGuidance,
        language: AppPreferencesStore.Language
    ) -> String {
        if let dm = guidance.dayMasterLabelZh, let pillar = guidance.dayPillarLabel {
            if let god = guidance.tenGodZh, !god.isEmpty {
                return language == .en
                    ? "Day Master \(dm) · \(god) · 流日\(pillar)"
                    : "\(dm) · \(god) · 流日\(pillar)"
            }
            return language == .en
                ? "Day Master \(dm) · 流日\(pillar)"
                : "\(dm) · 流日\(pillar)"
        }
        if let focus = guidance.focus.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty {
            return language == .en ? "BaZi focus · \(focus)" : "八字焦點 · \(focus)"
        }
        return language == .en ? SoftCopy.baziFallbackEn : SoftCopy.baziFallbackZh
    }

    /// 紫微 peek — palace / transit clause from Daily surface (no Chart navigation).
    static func ziweiPeekClause(
        _ raw: String?,
        language: AppPreferencesStore.Language
    ) -> String {
        let trimmed = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }
        return language == .en ? SoftCopy.ziweiFallbackEn : SoftCopy.ziweiFallbackZh
    }

    /// True when lead or peek pair clearly references both systems.
    static func isDualAware(lead: String, bazi: String, ziwei: String) -> Bool {
        let blob = "\(lead)\(bazi)\(ziwei)"
        let hasBazi = blob.contains("八字")
            || blob.contains("日主")
            || blob.contains("流日")
            || blob.contains("Day Master")
            || blob.contains("BaZi")
        let hasZiwei = blob.contains("紫微")
            || blob.contains("流日入")
            || blob.contains("Zi Wei")
            || blob.contains("palace")
            || blob.contains("宮")
        // Peek always supplies both clauses → dual-aware skim even if lead is agency-only.
        return (hasBazi && hasZiwei) || (!bazi.isEmpty && !ziwei.isEmpty)
    }

    /// Strip banned fear / upsell fragments from the lead (defensive).
    static func sanitizeLead(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        for banned in bannedLeadFragments {
            if text.localizedCaseInsensitiveContains(banned) {
                // Soften by emptying — caller shows skeleton rather than fear copy.
                return ""
            }
        }
        return text
    }

    static func containsBannedLead(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedLeadFragments.contains { frag in
            lower.contains(frag.lowercased())
        }
    }

    private static func truncate(_ text: String, maxChars: Int) -> String {
        guard text.count > maxChars else { return text }
        let idx = text.index(text.startIndex, offsetBy: maxChars)
        return String(text[..<idx]).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }

    // MARK: - Types

    struct Content: Equatable, Sendable {
        let lead: String
        let supporting: String
        let baziClause: String
        let ziweiClause: String
        let isDualAware: Bool
        /// Empty lead → calm skeleton (no spinner-only void).
        let isSkeleton: Bool
    }

    enum SoftCopy {
        static let supportFallbackZh = "先看一句，再決定要不要往下走。"
        static let supportFallbackEn = "One line first — go deeper only if you want."
        static let baziFallbackZh = "八字流日 · 今日節奏"
        static let baziFallbackEn = "BaZi day · today’s pace"
        static let ziweiFallbackZh = "紫微流日 · 今日宮位"
        static let ziweiFallbackEn = "Zi Wei day · today’s palace"
        static let peekLabelZh = "八字 · 紫微"
        static let peekLabelEn = "BaZi · Zi Wei"
        static let peekHideZh = "收起雙句"
        static let peekHideEn = "Hide dual lines"
        static let doneCTAZh = "今日已讀"
        static let doneCTAEn = "Mark today read"
        static let skeletonLeadZh = "今日一句準備中"
        static let skeletonLeadEn = "Today’s line is settling"
    }
}

private extension String {
    var nilIfEmpty: String? {
        let t = trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}
