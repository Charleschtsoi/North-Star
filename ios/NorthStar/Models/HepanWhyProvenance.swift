import Foundation

/// 合盤 「何以如此」 dual provenance for 相處節奏 (NS-133).
///
/// Calm, finite sheet explaining *why this weather / today glance* with at most
/// two grounding bullets — one 八字 factor + one 紫微 factor — under the active
/// NS-91 lens. Reuses NS-36 dual scores / NS-105 weather bands; never invents
/// astrology, never dumps a friend’s raw birth strings or full palace grid
/// (NS-119 summary scope). Free 1-friend MVP includes provenance.
enum HepanWhyProvenance {
    /// Analytics — user opens 「何以如此」 sheet (outside `coreFunnel`).
    static let openEvent = "hepan_why_open"
    /// Analytics — sheet dismissed / finished reading (finite close).
    static let completeEvent = "hepan_why_complete"
    /// Analytics — sheet painted with both 八字 + 紫微 bullets.
    static let dualShownEvent = "hepan_why_dual_shown"

    /// Hard cap — exactly two grounding bullets max (八字 + 紫微).
    static let maxBullets = 2

    /// Soft length budget per bullet (~1–2 short 繁中 sentences).
    static let maxCharsPerBullet = 72

    /// Soft length budget for the agency sentence.
    static let maxCharsAgency = 48

    /// Forbidden fate / fear / medical / financial fragments (AC + NS-40 / NS-51).
    static let bannedFragments: [String] = [
        "大凶",
        "不合該分手",
        "不合婚",
        "不合盤",
        "不宜往來",
        "注定不合",
        "命運已定",
        "神煞",
        "揭開命運",
        "再不看會",
        "錯過就",
        "保證獲利",
        "必賺",
        "治病",
        "會死",
        "無解",
        "paywall",
        "升級解鎖",
        "訂閱才能",
        "FOMO",
        "streak",
        "compatibility %",
        "命中註定",
        "birth_date",
        "birth_time",
        "十二宮網格",
        "完整命盤",
    ]

    // MARK: - Types

    enum System: String, Equatable, Sendable {
        case bazi
        case ziwei
    }

    /// One grounding bullet — plain summary dynamics, never a jargon grid.
    struct Bullet: Equatable, Identifiable, Sendable {
        /// Stable factor id from dual payload / weather band (not PII).
        let factorId: String
        let system: System
        let text: String

        var id: String { "\(system.rawValue).\(factorId)" }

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

    /// Resolved sheet content for one accepted friendship.
    struct Content: Equatable, Sendable, Identifiable {
        let id: String
        let friendId: String
        let friendUsername: String
        let lens: HepanRelationshipLens
        /// 0…2 bullets; empty → hide the control (never invent).
        let bullets: [Bullet]
        /// Soft note when only one system has factors (never invent the other).
        let softDivergeNoteZh: String?
        let softDivergeNoteEn: String?
        /// One agency sentence under the active lens (“可以怎麼相處”).
        let agencyZh: String
        let agencyEn: String?
        /// Always true for free 1-friend MVP — not a paywall teaser.
        let showsFull: Bool
        /// Optional self-chart hop (NS-69); never friend full chart unless NS-119 mutual.
        let allowsSelfChartHop: Bool

        var isEmpty: Bool { bullets.isEmpty && softDivergeNoteZh == nil }
        var hasBazi: Bool { bullets.contains { $0.system == .bazi } }
        var hasZiwei: Bool { bullets.contains { $0.system == .ziwei } }
        var showsDual: Bool { hasBazi && hasZiwei }

        func softDivergeNote(language: AppPreferencesStore.Language) -> String? {
            if language == .en {
                if let softDivergeNoteEn, !softDivergeNoteEn.isEmpty { return softDivergeNoteEn }
            }
            return softDivergeNoteZh.flatMap { $0.isEmpty ? nil : $0 }
        }

        func agency(language: AppPreferencesStore.Language) -> String {
            if language == .en, let agencyEn, !agencyEn.isEmpty {
                return agencyEn
            }
            return agencyZh
        }
    }

    // MARK: - Soft copy

    enum SoftCopy {
        static let controlZh = "何以如此"
        static let controlEn = "Why this"
        static let sheetTitleZh = "何以如此"
        static let sheetTitleEn = "Why this rhythm"
        static let pairHeaderZh = "相處節奏依據"
        static let pairHeaderEn = "Shared-rhythm grounding"
        static let agencyLabelZh = "可以怎麼相處"
        static let agencyLabelEn = "How you might relate"
        static let softDivergeZh = "這一側暫時資料較薄——先看已有的盤面依據，不硬湊另一系。"
        static let softDivergeEn = "One side is thin today — we show only grounded factors, never invent the other."
        static let dismissZh = "知道了"
        static let dismissEn = "Got it"
        static let chartHopZh = "在命盤看看"
        static let chartHopEn = "See on my chart"
        static let freeNoteZh = "免費合盤同樣顯示完整何以如此"
        static let freeNoteEn = "Free 合盤 still shows the full why"
        static let dualGroundingZh = "八字 × 紫微"
        static let dualGroundingEn = "BaZi × Zi Wei"
    }

    // MARK: - Resolve

    /// Build dual provenance from NS-36 compare + NS-91 lens (template bank).
    ///
    /// - Parameters:
    ///   - compare: Dual 八字 / 紫微 scores (summary dynamics only).
    ///   - friendId / friendUsername: Pair identity for sheet header (not birth PII).
    ///   - lens: Active relationship lens (友情 default).
    ///   - allowsSelfChartHop: Soft 「在命盤看看」 for **self** only.
    static func resolve(
        compare: CompatibilityCompareDTO,
        friendId: String,
        friendUsername: String,
        lens: HepanRelationshipLens = .default,
        allowsSelfChartHop: Bool = true
    ) -> Content {
        let baziBand = HepanRhythmBand.from(score: compare.baziScore)
        let ziweiBand = HepanRhythmBand.from(score: compare.ziweiScore)
        let bazi = baziBullet(band: baziBand, lens: lens, score: compare.baziScore)
        let ziwei = ziweiBullet(band: ziweiBand, lens: lens, score: compare.ziweiScore)
        return assemble(
            friendId: friendId,
            friendUsername: friendUsername,
            lens: lens,
            bazi: bazi,
            ziwei: ziwei,
            allowsSelfChartHop: allowsSelfChartHop
        )
    }

    /// Explicit factor-pair resolve (tests / future API whyBazi|whyZiwei payloads).
    ///
    /// Missing side → soft-diverge note; never invent astrology claims.
    static func resolve(
        friendId: String,
        friendUsername: String,
        lens: HepanRelationshipLens,
        whyBazi: (factorId: String, plainLine: String)?,
        whyZiwei: (factorId: String, plainLine: String)?,
        allowsSelfChartHop: Bool = true
    ) -> Content {
        let bazi: Bullet? = whyBazi.flatMap { pair in
            let text = clamp(sanitize(pair.plainLine), maxChars: maxCharsPerBullet)
            guard !text.isEmpty else { return nil }
            return Bullet(factorId: pair.factorId, system: .bazi, text: text)
        }
        let ziwei: Bullet? = whyZiwei.flatMap { pair in
            let text = clamp(sanitize(pair.plainLine), maxChars: maxCharsPerBullet)
            guard !text.isEmpty else { return nil }
            return Bullet(factorId: pair.factorId, system: .ziwei, text: text)
        }
        return assemble(
            friendId: friendId,
            friendUsername: friendUsername,
            lens: lens,
            bazi: bazi,
            ziwei: ziwei,
            allowsSelfChartHop: allowsSelfChartHop
        )
    }

    private static func assemble(
        friendId: String,
        friendUsername: String,
        lens: HepanRelationshipLens,
        bazi: Bullet?,
        ziwei: Bullet?,
        allowsSelfChartHop: Bool
    ) -> Content {
        var bullets: [Bullet] = []
        if let bazi { bullets.append(bazi) }
        if let ziwei { bullets.append(ziwei) }
        bullets = Array(bullets.prefix(maxBullets))

        let softNote: (String, String)?
        if bullets.count == 1 {
            softNote = (SoftCopy.softDivergeZh, SoftCopy.softDivergeEn)
        } else {
            softNote = nil
        }

        let (agencyZh, agencyEn) = agencyPair(lens: lens, friendUsername: friendUsername)

        return Content(
            id: "hepan.why.\(friendId).\(lens.rawValue)",
            friendId: friendId,
            friendUsername: friendUsername,
            lens: lens,
            bullets: bullets,
            softDivergeNoteZh: softNote.map { sanitize($0.0) },
            softDivergeNoteEn: softNote.map { sanitize($0.1) },
            agencyZh: clamp(sanitize(agencyZh), maxChars: maxCharsAgency),
            agencyEn: clamp(sanitize(agencyEn), maxChars: maxCharsAgency),
            showsFull: true,
            allowsSelfChartHop: allowsSelfChartHop
        )
    }

    // MARK: - Template banks (summary dynamics only)

    private static func baziBullet(
        band: HepanRhythmBand,
        lens: HepanRelationshipLens,
        score: Int
    ) -> Bullet? {
        _ = score
        let factorId = "bazi.rhythm.\(band.rawValue).\(lens.rawValue)"
        let text: String
        switch (band, lens) {
        case (.smooth, .friendship):
            text = "八字節奏偏順暢——談資多在共享節奏，不必比誰更對。"
        case (.smooth, .love):
            text = "八字節奏偏順暢——先把力氣留給溫柔的一句，不是宣判。"
        case (.smooth, .career):
            text = "八字節奏偏順暢——協作可先對齊一件小事。"
        case (.notice, .friendship):
            text = "八字節奏偏留意——步調差一點時，先約一個輕鬆時間點。"
        case (.notice, .love):
            text = "八字節奏偏留意——想快說時，先聽完再說一次「我懂了」。"
        case (.notice, .career):
            text = "八字節奏偏留意——推進前先用文字確認時程。"
        case (.practice, .friendship):
            text = "八字節奏可練習——差異當成談資，不是合婚門檻。"
        case (.practice, .love):
            text = "八字節奏可練習——可練習的溝通勝過注定論。"
        case (.practice, .career):
            text = "八字節奏可練習——找彼此能補上的一角，不排名。"
        }
        let clamped = clamp(sanitize(text), maxChars: maxCharsPerBullet)
        guard !clamped.isEmpty else { return nil }
        return Bullet(factorId: factorId, system: .bazi, text: clamped)
    }

    private static func ziweiBullet(
        band: HepanRhythmBand,
        lens: HepanRelationshipLens,
        score: Int
    ) -> Bullet? {
        _ = score
        let factorId = "ziwei.rhythm.\(band.rawValue).\(lens.rawValue)"
        let theme: String
        switch lens {
        case .friendship: theme = "交友／福德"
        case .love: theme = "夫妻宮／感情"
        case .career: theme = "官祿／助力"
        }
        let text: String
        switch band {
        case .smooth:
            text = "紫微節奏偏順暢——\(theme)空間開闊，留一句輕的確認就好。"
        case .notice:
            text = "紫微節奏偏留意——\(theme)想先安半拍，問感受而不宣判。"
        case .practice:
            text = "紫微節奏可練習——\(theme)是房間提示，不是好壞分數。"
        }
        let clamped = clamp(sanitize(text), maxChars: maxCharsPerBullet)
        guard !clamped.isEmpty else { return nil }
        return Bullet(factorId: factorId, system: .ziwei, text: clamped)
    }

    private static func agencyPair(
        lens: HepanRelationshipLens,
        friendUsername: String
    ) -> (String, String) {
        switch lens {
        case .friendship:
            return (
                "今天可選：和 @\(friendUsername) 留一句輕問候。",
                "Optional: one light hello with @\(friendUsername)."
            )
        case .love:
            return (
                "今天可選：和 @\(friendUsername) 先聽一句，再決定要不要回應。",
                "Optional: listen once with @\(friendUsername), then choose."
            )
        case .career:
            return (
                "今天可選：和 @\(friendUsername) 只對齊一件可完成的小事。",
                "Optional: align one finishable item with @\(friendUsername)."
            )
        }
    }

    // MARK: - Ban / sanitize

    static func containsBannedFragment(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedFragments.contains { frag in
            lower.contains(frag.lowercased())
        }
    }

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

    static func isCalmControlLabel(_ label: String) -> Bool {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if trimmed.contains("揭開命運") { return false }
        if trimmed.contains("%") { return false }
        return !containsBannedFragment(trimmed)
    }

    /// Summary-scope guard — never surface birth / full-grid dumps in why copy.
    static func respectsSummaryScope(_ text: String) -> Bool {
        let banned = ["birth_date", "birth_time", "十二宮網格", "完整命盤", "年柱", "月柱", "時柱", "疾厄宮表"]
        let lower = text.lowercased()
        return !banned.contains { lower.contains($0.lowercased()) }
    }

    static func clamp(_ text: String, maxChars: Int) -> String {
        guard text.count > maxChars else { return text }
        let idx = text.index(text.startIndex, offsetBy: maxChars)
        return String(text[..<idx]).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}
