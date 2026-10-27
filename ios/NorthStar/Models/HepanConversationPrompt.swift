import Foundation

/// One gentle 合盤 conversation starter (NS-67).
///
/// Grounded in dual 八字×紫微 overlap already computed for the friend match.
/// Non-judgmental: invite talk, never rank the friend as a "bad match".
struct HepanConversationPrompt: Equatable, Identifiable, Sendable {
    let id: String
    /// Prompt in 繁體中文 (primary).
    let textZh: String
    /// Optional English secondary line.
    let textEn: String?
    /// Which dual-system factor anchored the prompt (`bazi`, `ziwei`, `dual`, `category`).
    let anchor: String

    func text(language: AppPreferencesStore.Language) -> String {
        if language == .en, let textEn, !textEn.isEmpty {
            return textEn
        }
        return textZh
    }
}

/// Day-bound bundle shown on compatibility detail as 「今日可聊」.
struct HepanConversationPromptBundle: Equatable, Identifiable, Sendable {
    /// Stable id: `hepan.prompt.{dayKey}.{friendId}`.
    let id: String
    let dayKey: String
    let friendId: String
    let friendUsername: String
    let category: String
    /// 1–2 prompts for offline conversation.
    let prompts: [HepanConversationPrompt]

    /// Card title (繁中).
    static let titleZh = "今日可聊"
    /// Card title (EN).
    static let titleEn = "Talk about today"

    func title(language: AppPreferencesStore.Language) -> String {
        language == .en ? Self.titleEn : Self.titleZh
    }

    /// Plain-text payload for the optional share sheet (prompts only; no scores).
    var shareText: String {
        let body = prompts.map(\.textZh).joined(separator: "\n")
        return "【北辰 · 今日可聊】與 @\(friendUsername)\n\(body)"
    }
}

/// Localization keys for 合盤 conversation-starter chrome (NS-67).
enum HepanConversationPromptKeys {
    static let title = "hepan_prompt.title"
    static let subtitle = "hepan_prompt.subtitle"
    static let share = "hepan_prompt.share"
    static let shareHint = "hepan_prompt.share_hint"

    static let all: [String] = [title, subtitle, share, shareHint]
}

/// Bilingual chrome for the 「今日可聊」 card.
enum HepanConversationPromptL10n {
    private static let zhHant: [String: String] = [
        HepanConversationPromptKeys.title: "今日可聊",
        HepanConversationPromptKeys.subtitle: "從你們的八字與紫微重疊裡，挑一句輕鬆開口。",
        HepanConversationPromptKeys.share: "分享話題",
        HepanConversationPromptKeys.shareHint: "可選 · 只分享話題文字，不含分數",
    ]

    private static let en: [String: String] = [
        HepanConversationPromptKeys.title: "Talk about today",
        HepanConversationPromptKeys.subtitle: "Gentle openers from your dual 八字 × 紫微 overlap.",
        HepanConversationPromptKeys.share: "Share prompt",
        HepanConversationPromptKeys.shareHint: "Optional · prompt text only, no scores",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }
}

/// Template prompts from compatibility factors (NS-67).
///
/// Deterministic, day-bound selection — LLM polish can wrap later; safety filter
/// (NS-40) bans ranking / shame / surveillance language.
enum HepanConversationPromptLibrary {
    /// Fragments that rank friends as bad matches — forbidden on prompts,
    /// push, and home surfaces (NS-67 AC).
    static let bannedRankingFragments: [String] = [
        "壞配",
        "差配",
        "低配",
        "爛配",
        "不合盤",
        "不合婚",
        "大凶",
        "不宜往來",
        "最差朋友",
        "最差配對",
        "配對失敗",
        "分數太低",
        "不適合做朋友",
        "不適合在一起",
        "注定不合",
        "bad match",
        "worst match",
        "incompatible friend",
        "low compatibility friend",
    ]

    /// True when copy ranks or shames a friend match.
    static func containsBannedRankingLanguage(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return bannedRankingFragments.contains { fragment in
            lowered.contains(fragment.lowercased())
        }
    }

    /// Build 1–2 day-bound prompts from an existing dual compare payload.
    ///
    /// - Parameter lens: NS-91 relationship lens. When set, retargets category
    ///   prompts without changing underlying dual scores (same-session switch).
    static func resolve(
        compare: CompatibilityCompareDTO,
        friendId: String,
        friendUsername: String,
        dayMasterStem: String? = nil,
        mingGongStars: [String] = [],
        lens: HepanRelationshipLens? = nil,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> HepanConversationPromptBundle {
        let activeLens = lens ?? HepanRelationshipLens(rawValue: compare.category) ?? .default
        let dayKey = Self.dayKey(for: now, calendar: calendar)
        let seed = abs("\(dayKey)|\(friendId)|\(activeLens.rawValue)".hashValue)

        var prompts: [HepanConversationPrompt] = []

        // Prompt 1 — dual overlap lead (八字 vs 紫微 balance).
        let dual = dualOverlapPrompt(
            compare: compare,
            dayMasterStem: dayMasterStem,
            mingGongStars: mingGongStars,
            seed: seed
        )
        prompts.append(dual)

        // Prompt 2 — lens-framed (友情 default when unspecified).
        let categoryPrompt = categoryPrompt(
            lens: activeLens,
            friendUsername: friendUsername,
            seed: seed &+ 17
        )
        prompts.append(categoryPrompt)

        // Keep 1–2; drop second if identical after scrub.
        var unique = [HepanConversationPrompt]()
        for prompt in prompts {
            let scrubbed = scrub(prompt)
            if !unique.contains(where: { $0.textZh == scrubbed.textZh }) {
                unique.append(scrubbed)
            }
            if unique.count == 2 { break }
        }
        if unique.isEmpty {
            unique = [scrub(fallbackPrompt(seed: seed))]
        }

        return HepanConversationPromptBundle(
            id: "hepan.prompt.\(dayKey).\(friendId).\(activeLens.rawValue)",
            dayKey: dayKey,
            friendId: friendId,
            friendUsername: friendUsername,
            category: activeLens.rawValue,
            prompts: unique
        )
    }

    // MARK: - Internals

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 0
        let m = comps.month ?? 0
        let d = comps.day ?? 0
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    private static func dualOverlapPrompt(
        compare: CompatibilityCompareDTO,
        dayMasterStem: String?,
        mingGongStars: [String],
        seed: Int
    ) -> HepanConversationPrompt {
        let bazi = compare.baziScore
        let ziwei = compare.ziweiScore
        let stem = (dayMasterStem?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap {
            $0.isEmpty ? nil : String($0.prefix(1))
        }
        let ming = mingGongStars.first

        if abs(bazi - ziwei) <= 5 {
            let variants: [(String, String, String)] = [
                (
                    "balanced.a",
                    "八字與紫微今天都指向同一種節奏：適合聊聊最近各自在忙什麼，不用比較誰更忙。",
                    "BaZi and Zi Wei both point to the same rhythm today — ask what each of you has been quietly busy with."
                ),
                (
                    "balanced.b",
                    "雙盤重疊處很溫和。問一句：「這週有哪件小事，想跟我分享嗎？」",
                    "Your dual overlap is gentle. Try: “What’s one small thing from this week you’d like to share?”"
                ),
            ]
            let pick = variants[seed % variants.count]
            return HepanConversationPrompt(
                id: pick.0,
                textZh: pick.1,
                textEn: pick.2,
                anchor: "dual"
            )
        }

        if bazi >= ziwei {
            var zh = "八字這側的相處線索比較清楚。"
            var en = "The BaZi side of your overlap is clearer today."
            if let stem {
                zh += "從日主\(stem)的節奏出發，問問對方最近想慢下來還是往前衝。"
                en += " Starting from day-master \(stem), ask whether they want to slow down or lean forward."
            } else {
                zh += "問問對方：最近比較需要空間，還是想一起做事？"
                en += " Ask whether they need space or want to do something together."
            }
            return HepanConversationPrompt(
                id: "bazi.lead",
                textZh: zh,
                textEn: en,
                anchor: "bazi"
            )
        }

        var zh = "紫微這側的宮位節奏比較鮮明。"
        var en = "The Zi Wei side of your overlap feels vivid today."
        if let ming {
            zh += "命宮見\(ming)的意象，可以聊聊「最近什麼讓你覺得被看見」。"
            en += " With \(ming) coloring 命宮, ask what made them feel seen lately."
        } else {
            zh += "問問對方：最近哪種場合讓你最自在？"
            en += " Ask which setting has felt most at ease for them."
        }
        return HepanConversationPrompt(
            id: "ziwei.lead",
            textZh: zh,
            textEn: en,
            anchor: "ziwei"
        )
    }

    private static func categoryPrompt(
        lens: HepanRelationshipLens,
        friendUsername: String,
        seed: Int
    ) -> HepanConversationPrompt {
        switch lens {
        case .love:
            let options = [
                (
                    "cat.love.a",
                    "以愛情鏡頭看今天：問一句「我們最近哪次對話，讓你覺得被好好聽進去？」",
                    "Through the love lens: ask which recent conversation made them feel truly heard."
                ),
                (
                    "cat.love.b",
                    "不必評分。試試可練習的溝通：「如果今晚只聊一件小事，你想聊什麼？」",
                    "No scorekeeping. Try practicable talk: “If we only talk about one small thing tonight, what would it be?”"
                ),
            ]
            let pick = options[seed % options.count]
            return HepanConversationPrompt(
                id: pick.0, textZh: pick.1, textEn: pick.2, anchor: "category"
            )
        case .career:
            let options = [
                (
                    "cat.career.a",
                    "事業夥伴鏡頭：問「這週哪件工作小事，值得我們一起複盤？」",
                    "Career-partner lens: ask which small work moment this week is worth reviewing together."
                ),
                (
                    "cat.career.b",
                    "用協作代替比較。試試：「我可以幫你擋掉什麼干擾？」",
                    "Prefer collaboration over comparison. Try: “What distraction can I help shield you from?”"
                ),
            ]
            let pick = options[seed % options.count]
            return HepanConversationPrompt(
                id: pick.0, textZh: pick.1, textEn: pick.2, anchor: "category"
            )
        case .friendship:
            // 友情 (default) → friendship framing.
            let options = [
                (
                    "cat.friend.a",
                    "友情鏡頭：跟 @\(friendUsername) 說「最近有沒有一部片子／一首歌，想推薦給我？」",
                    "Friendship lens: ask @\(friendUsername) for a film or song they’d recommend."
                ),
                (
                    "cat.friend.b",
                    "合盤看相處節奏，不是排名。問一句：「這週哪一刻讓你笑出來？」就夠了。",
                    "合盤 is shared rhythm, not a ranking. Ask: “What made you laugh this week?” — that’s enough."
                ),
            ]
            let pick = options[seed % options.count]
            return HepanConversationPrompt(
                id: pick.0, textZh: pick.1, textEn: pick.2, anchor: "category"
            )
        }
    }

    private static func fallbackPrompt(seed: Int) -> HepanConversationPrompt {
        let options = [
            (
                "fallback.a",
                "今天適合輕輕開口：問對方「最近哪件小事，想被記得？」",
                "A gentle opener: ask what small thing they’d like remembered."
            ),
            (
                "fallback.b",
                "不必比較分數。聊聊「我們下次想一起做什麼」就好。",
                "Skip the score. Ask what you’d like to do together next."
            ),
        ]
        let pick = options[seed % options.count]
        return HepanConversationPrompt(
            id: pick.0, textZh: pick.1, textEn: pick.2, anchor: "dual"
        )
    }

    private static func scrub(_ prompt: HepanConversationPrompt) -> HepanConversationPrompt {
        if containsBannedRankingLanguage(prompt.textZh)
            || (prompt.textEn.map(containsBannedRankingLanguage) ?? false)
        {
            return fallbackPrompt(seed: 0)
        }
        return prompt
    }
}
