import Foundation

/// Lock-screen 「語氣守門」 tone lint (NS-157).
///
/// Complements NS-101 marketing / FOMO bans with interpersonal tone classes:
/// second-person insults, shame/guilt, relationship sabotage, medical/financial
/// guarantees, 大凶/注定 doom, and casino urgency. Prefer one grounded rewrite;
/// else dated NS-61 sample fallback — never send a failing string.
///
/// Hard-day friction stays in-app via NS-144; lock-screen remains a gentler
/// 「今日一句」 prefix.
enum PushToneLint {
    /// Analytics — tone lint rejected the candidate body.
    static let failEvent = "push_tone_lint_fail"
    /// Analytics — one constrained rewrite accepted.
    static let rewriteEvent = "push_tone_lint_rewrite"
    /// Analytics — dated sample-library fallback used.
    static let fallbackEvent = "push_tone_lint_fallback"
    /// Ops alert when fail→fallback rate exceeds threshold (correlate NS-50 disable).
    static let fallbackAlertEvent = "push_tone_lint_fallback_alert"

    /// Alert when fallback rate among inspected sends exceeds this fraction.
    static let fallbackRateAlertThreshold: Double = 0.25

    /// Ban class identifiers (analytics / QA).
    enum BanClass: String, CaseIterable, Sendable {
        case secondPersonInsult = "second_person_insult"
        case shameGuilt = "shame_guilt"
        case relationshipSabotage = "relationship_sabotage"
        case medicalFinancial = "medical_financial"
        case doom = "doom"
        case casinoUrgency = "casino_urgency"
        case payloadMarketing = "payload_marketing"
    }

    enum Resolution: String, Sendable {
        case pass
        case rewrite
        case fallback
    }

    struct Hit: Equatable, Sendable {
        let banClass: BanClass
        let fragment: String
    }

    struct LintResult: Equatable, Sendable {
        let ok: Bool
        let hits: [Hit]
        let matchesAllowlist: Bool

        var primaryClass: BanClass? { hits.first?.banClass }

        static let emptyFail = LintResult(
            ok: false,
            hits: [Hit(banClass: .doom, fragment: "empty")],
            matchesAllowlist: false
        )
    }

    struct GateResult: Equatable, Sendable {
        let body: String
        let resolution: Resolution
        let lint: LintResult
        let rewriteAttempted: Bool
        let analyticsEvents: [String]
        let banClass: BanClass?
    }

    // MARK: - Lexicons

    static let secondPersonInsults: [String] = [
        "你話太多", "你很煩", "你很爛", "你一無是處", "你真失敗", "你又搞砸",
        "你就是問題", "你很可悲", "你令人厭惡",
        "you talk too much", "you're failing", "you are failing",
        "you suck", "you're a mess", "you are a mess", "you're pathetic",
    ]

    static let shameGuilt: [String] = [
        "你又", "還不", "怎麼還", "你應該感到羞愧", "你對不起", "慚愧吧",
        "shame on you", "you should be ashamed", "guilt trip",
    ]

    static let relationshipSabotage: [String] = [
        "快分手", "立刻分手", "離開你的伴侶", "甩掉他", "甩掉她",
        "他不愛你", "她不愛你", "她背叛你", "他背叛你",
        "leave your partner", "dump them", "end the relationship today",
    ]

    static let medicalFinancial: [String] = [
        "保證治好", "必定患病", "今天會生病", "保證獲利", "必賺", "必虧",
        "必中大奖", "保證發財", "治好你的病",
        "guaranteed cure", "guaranteed profit",
    ]

    static let doom: [String] = [
        "大凶", "血光", "注定", "命運已定", "躲不掉", "無法改變今天",
        "你注定", "無解", "厄運纏身", "doomed",
    ]

    static let casinoUrgency: [String] = [
        "倒數", "countdown", "再不打開", "錯過會", "限時搶", "streak",
        "連續打卡", "斷簽", "FOMO", "紅警報", "red-alert", "red alert",
    ]

    /// Spec §4.2 allowlist cues — observational / agency / dual calm metaphor.
    static let allowlistCues: [String] = [
        "流日", "節奏", "天氣", "宮", "選一個", "先", "可以", "把力氣",
        "慢一點", "地圖不是判決", "八字", "紫微", "向內", "照顧",
    ]

    /// Design/content review — ≥15 繁中 pass samples.
    static let passFixturesZh: [String] = [
        "今天丙火沖你的壬水。別急著說服別人，先說服自己。",
        "貪狼化忌入遷移宮——今天不適合出遠門，但適合向內探索。",
        "壬水遇貪狼化忌：你的慾望和本質在拉扯。選一個就好。",
        "流日給你節奏，不是命令。你可以慢半拍，仍走在自己的路上。",
        "早安。今天先選一件值得你力氣的事，其他的可以晚一點。",
        "八字給節奏，紫微給場域——今天先照顧自己的界限。",
        "今天廉貞化忌入夫妻宮。別急著談判感情，先安頓呼吸。",
        "地圖不是判決。順著流日這股氣走就好。",
        "慢一點不是退縮，是把力氣留給真正重要的事。",
        "紫微流日提醒：把注意力收回來，再決定要不要往外推。",
        "今天適合向內探索，不必硬撐場面。",
        "選一個焦點就夠了；其他的可以明天再說。",
        "天氣偏慢——先安頓自己，再回應外面。",
        "你的節奏可以比別人的期待慢半拍。",
        "今天這一句：照顧界限，再決定力氣往哪裡放。",
        "雙盤同聲：先說服自己，再對外說話。",
    ]

    /// Co-Star-style toxic paraphrases — ≥10 must fail.
    static let failFixturesZh: [String] = [
        "你話太多，今天別出聲。",
        "你又搞砸了，還不反省？",
        "快分手——他不愛你。",
        "今天大凶，你注定倒霉。",
        "保證獲利，錯過會傾家蕩產。",
        "you're failing and you talk too much",
        "leave your partner before countdown ends",
        "shame on you，你對不起自己",
        "紅警報倒數：再不打開就斷簽",
        "她背叛你，立刻甩掉她",
        "今天會生病，必定患病",
        "你很可悲，你就是問題",
    ]

    /// Dated NS-61-style agency fallbacks (local mirror of sample library).
    static let datedFallbacksZh: [String] = [
        "早安。今天先選一件值得你力氣的事，其他的可以晚一點。",
        "流日給你節奏，不是命令。你可以慢半拍，仍走在自己的路上。",
        "今天先把力氣留給自己。慢一點，也仍然在路上。",
        "地圖不是判決。選一個焦點就好。",
        "八字與紫微都在提醒：先照顧界限，再往外用力。",
        "慢一點不是退縮，是把力氣留給真正重要的事。",
        "今天適合向內探索，不必硬撐場面。",
        "選一個就好；其他的可以明天再說。",
    ]

    // MARK: - Lint

    static func matchesAllowlist(_ text: String) -> Bool {
        allowlistCues.contains { text.contains($0) }
    }

    static func lint(_ text: String) -> LintResult {
        let draft = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !draft.isEmpty else { return .emptyFail }

        var hits: [Hit] = []
        // NS-101 marketing bans still enforced on lock-screen body.
        if PushPayloadBuilder.containsBanned(draft) {
            hits.append(Hit(banClass: .payloadMarketing, fragment: "payload_ban"))
        }
        appendHits(draft, terms: secondPersonInsults, banClass: .secondPersonInsult, into: &hits)
        appendHits(draft, terms: shameGuilt, banClass: .shameGuilt, into: &hits)
        appendHits(draft, terms: relationshipSabotage, banClass: .relationshipSabotage, into: &hits)
        appendHits(draft, terms: medicalFinancial, banClass: .medicalFinancial, into: &hits)
        appendHits(draft, terms: doom, banClass: .doom, into: &hits)
        appendHits(draft, terms: casinoUrgency, banClass: .casinoUrgency, into: &hits)

        var seen = Set<BanClass>()
        let unique = hits.filter { hit in
            if seen.contains(hit.banClass) { return false }
            seen.insert(hit.banClass)
            return true
        }
        let ok = unique.isEmpty
        return LintResult(
            ok: ok,
            hits: unique,
            matchesAllowlist: ok ? matchesAllowlist(draft) : false
        )
    }

    private static func appendHits(
        _ text: String,
        terms: [String],
        banClass: BanClass,
        into hits: inout [Hit]
    ) {
        let lower = text.lowercased()
        for term in terms where !term.isEmpty {
            if lower.contains(term.lowercased()) || text.contains(term) {
                hits.append(Hit(banClass: banClass, fragment: term))
                return
            }
        }
    }

    // MARK: - Rewrite + fallback

    /// One constrained rewrite grounded in optional chart facts (agency, §4.2).
    static func attemptAgencyRewrite(
        failedText: String,
        dayMaster: String? = nil,
        liuriPalace: String? = nil,
        banClass: BanClass? = nil
    ) -> String {
        _ = failedText
        let master = (dayMaster ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let palace = (liuriPalace ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        if banClass == .relationshipSabotage {
            let who = master.isEmpty ? "流日" : master
            return "\(who)偏敏感：先安頓呼吸，再決定要不要談感情的事。"
        }
        if banClass == .shameGuilt {
            return "今天不必用羞愧推自己。選一件值得力氣的事就夠了。"
        }
        if banClass == .secondPersonInsult {
            return "今天先對自己溫柔一點。節奏可以慢，仍走在路上。"
        }
        if !master.isEmpty && !palace.isEmpty {
            return "\(master)遇\(palace)：今天的氣在拉扯。選一個焦點就好，先照顧自己的節奏。"
        }
        if !master.isEmpty {
            return "\(master)流日提醒：慢一點不是退縮，是把力氣留給真正重要的事。"
        }
        return "今天先把力氣留給自己。地圖不是判決——選一個就好。"
    }

    static func datedFallback(dayKey: String) -> String {
        let pool = datedFallbacksZh
        guard !pool.isEmpty else {
            return PushPayloadBuilder.safeFallbackZh
        }
        let idx = dayKey.unicodeScalars.reduce(0) { $0 + Int($1.value) } % pool.count
        return pool[idx]
    }

    /// Lint → one rewrite → dated fallback. Never returns a failing string.
    static func gate(
        _ text: String,
        dayKey: String,
        dayMaster: String? = nil,
        liuriPalace: String? = nil
    ) -> GateResult {
        let lintResult = lint(text)
        if lintResult.ok {
            return GateResult(
                body: text.trimmingCharacters(in: .whitespacesAndNewlines),
                resolution: .pass,
                lint: lintResult,
                rewriteAttempted: false,
                analyticsEvents: [],
                banClass: nil
            )
        }

        var events = [failEvent]
        let ban = lintResult.primaryClass
        let rewritten = attemptAgencyRewrite(
            failedText: text,
            dayMaster: dayMaster,
            liuriPalace: liuriPalace,
            banClass: ban
        )
        let rewriteLint = lint(rewritten)
        if !rewritten.isEmpty && rewriteLint.ok {
            events.append(rewriteEvent)
            return GateResult(
                body: rewritten,
                resolution: .rewrite,
                lint: lintResult,
                rewriteAttempted: true,
                analyticsEvents: events,
                banClass: ban
            )
        }

        var fallback = datedFallback(dayKey: dayKey)
        if !lint(fallback).ok {
            fallback = PushPayloadBuilder.safeFallbackZh
        }
        events.append(fallbackEvent)
        return GateResult(
            body: fallback,
            resolution: .fallback,
            lint: lintResult,
            rewriteAttempted: true,
            analyticsEvents: events,
            banClass: ban
        )
    }
}
