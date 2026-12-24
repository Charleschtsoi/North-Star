import Foundation

/// Explore 「同一件事 · 兩種說法」 dual-system life-theme bridge (NS-148).
///
/// Finite MVP cards (事業 / 財運 / 感情 / 身心) map one life question into
/// plain 八字 + 紫微 panels, then optional natal-tied 術語 via NS-134 disclosure.
/// Complements — never ranks — the two chart systems.
enum DualThemeBridge {
    /// Analytics — bridge card opened.
    static let openEvent = "explore_bridge_open"
    /// Analytics — both dual panels painted (finite complete).
    static let completeEvent = "explore_bridge_complete"
    /// Analytics — primary chart handoff / system toggle from bridge.
    static let chartToggleEvent = "explore_bridge_chart_toggle"
    /// Analytics — optional adjacent nudge after explicit close.
    static let nudgeShownEvent = "explore_bridge_nudge_shown"
    /// Analytics — soft return to Daily.
    static let dailyReturnEvent = "explore_bridge_daily_return"

    /// Soft length budget per 白話 panel (CJK ideograph = 1 word).
    static let maxWordsPerPanel = 60
    /// Free path: at most four life-theme cards (no infinite feed).
    static let freeThemeCap = 4

    /// Forbidden fear / ranking / marketplace fragments (NS-51 + NS-148 ban list).
    static let bannedFragments: [String] = [
        "不合",
        "注定",
        "大凶",
        "更準",
        "比較準",
        "比較準確",
        "more accurate",
        "better fate",
        "true fate",
        "保證獲利",
        "必賺",
        "治病",
        "會死",
        "開運商品",
        "改命商品",
        "再不看會",
        "錯過就",
        "揭開命運",
        "命運已定",
        "升級解鎖",
        "訂閱才能",
        "FOMO",
        "streak",
        "XP",
        "soulmate",
    ]

    // MARK: - Soft copy

    enum SoftCopy {
        static let sectionTitleZh = "同一件事 · 兩種說法"
        static let sectionTitleEn = "One theme · two dialects"
        static let sectionSubtitleZh = "同一件人生事，八字與紫微各說一句白話。"
        static let sectionSubtitleEn = "One life question, plain language from both charts."
        static let baziPanelZh = "八字怎麼說"
        static let baziPanelEn = "How 八字 says it"
        static let ziweiPanelZh = "紫微怎麼說"
        static let ziweiPanelEn = "How 紫微 says it"
        static let primaryCTAZh = "在你的盤上看看"
        static let primaryCTAEn = "See it on your chart"
        static let secondaryDailyZh = "回每日看看"
        static let secondaryDailyEn = "Back to Daily"
        // NS-149 — shared finite close copy.
        static let closeZh = ExploreSessionClose.SoftCopy.enoughZh
        static let closeEn = ExploreSessionClose.SoftCopy.enoughEn
        static let complementNoteZh = "兩張地圖，同一件事——節奏與領域互補，沒有高下之分。"
        static let complementNoteEn = "Two maps, one life — rhythm and domains complement; neither ranks higher."
        static let freeNoteZh = "免費可讀 · 四則主題"
        static let freeNoteEn = "Free · four themes"
        static let expandZh = ProgressiveExplain.SoftCopy.expandZh
        static let expandEn = ProgressiveExplain.SoftCopy.expandEn
        static let nudgeHeadlineZh = "下一個好奇"
        static let nudgeHeadlineEn = "Another curiosity"
        static let nudgeDismissZh = "先這樣"
        static let nudgeDismissEn = "That's enough"
        static let genericPlacementZh = "先同步你的命盤，再把術語對上你的宮位。"
        static let genericPlacementEn = "Sync your chart to map terms onto your palaces."
    }

    // MARK: - Theme id

    /// Stable theme ids — MVP free set is exactly these four.
    enum ThemeId: String, CaseIterable, Equatable, Sendable, Identifiable {
        case career = "career"
        case wealth = "wealth"
        case relationship = "relationship"
        case bodyMind = "body_mind"

        var id: String { rawValue }

        var titleZh: String {
            switch self {
            case .career: return "事業"
            case .wealth: return "財運"
            case .relationship: return "感情"
            case .bodyMind: return "身心"
            }
        }

        var titleEn: String {
            switch self {
            case .career: return "Career"
            case .wealth: return "Wealth"
            case .relationship: return "Relationships"
            case .bodyMind: return "Body & mind"
            }
        }

        /// 紫微 palace that owns this life domain (身心 → 疾厄).
        var ziweiPalaceZh: String {
            switch self {
            case .career: return "官祿"
            case .wealth: return "財帛"
            case .relationship: return "夫妻"
            case .bodyMind: return "疾厄"
            }
        }

        var ziweiGlossaryKey: String {
            "ziwei.palace.\(ziweiPalaceZh)"
        }

        var baziGlossaryKey: String {
            switch self {
            case .career, .relationship: return "bazi.shishen"
            case .wealth: return "bazi.shishen"
            case .bodyMind: return "bazi.day_master"
            }
        }
    }

    // MARK: - Chart handoff

    /// NS-69 handoff target for 「在你的盤上看看」.
    struct ChartHandoff: Equatable, Sendable {
        let glossaryKey: String
        let chartSystem: ChartSystem
        let highlight: ChartHighlightTarget

        var returnContext: ChartExploreReturnContext {
            ChartExploreReturnContext(
                glossaryKey: glossaryKey,
                chartSystem: chartSystem,
                highlight: highlight
            )
        }
    }

    // MARK: - Card

    /// One finite life-theme bridge card.
    struct Card: Equatable, Identifiable, Sendable {
        let themeId: ThemeId
        let plainQuestionZh: String
        let plainQuestionEn: String
        let baziPlainZh: String
        let baziPlainEn: String
        let ziweiPlainZh: String
        let ziweiPlainEn: String
        /// Display 術語 labels for 八字 expand (e.g. 正財 / 偏財).
        let baziTermLabels: [String]
        /// Display 術語 labels for 紫微 expand (e.g. 財帛宮).
        let ziweiTermLabels: [String]
        let baziTermKeys: [String]
        let ziweiTermKeys: [String]
        let baziMechanicZh: String
        let ziweiMechanicZh: String
        let chartHandoff: ChartHandoff

        var id: String { themeId.rawValue }

        func plainQuestion(language: AppPreferencesStore.Language) -> String {
            language == .en ? plainQuestionEn : plainQuestionZh
        }

        func baziPlain(language: AppPreferencesStore.Language) -> String {
            language == .en ? baziPlainEn : baziPlainZh
        }

        func ziweiPlain(language: AppPreferencesStore.Language) -> String {
            language == .en ? ziweiPlainEn : ziweiPlainZh
        }
    }

    // MARK: - Catalog (finite 4)

    /// Free-path catalog — exactly ``freeThemeCap`` cards, fixed order.
    static let catalog: [Card] = [
        Card(
            themeId: .career,
            plainQuestionZh: "今天我想看：工作怎麼走？",
            plainQuestionEn: "Today I want to see: how is work moving?",
            baziPlainZh: "八字把事業看成時間節奏——官殺像外在要求，食傷像你主動輸出。先問「這陣子該收斂還是推進」，不必一次判生死。",
            baziPlainEn: "BaZi reads career as timing — authority gods as outer demand, output gods as what you offer. Ask pace, not a final verdict.",
            ziweiPlainZh: "紫微用官祿宮標出事業領域：主星說風格，宮位說舞台。同一份工作，可從「節奏」與「場域」兩邊讀。",
            ziweiPlainEn: "Zi Wei maps career to the Career palace — stars for style, palace for stage. One job, two dialects.",
            baziTermLabels: ["正官", "七殺", "食神"],
            ziweiTermLabels: ["官祿宮"],
            baziTermKeys: ["bazi.shishen"],
            ziweiTermKeys: ["ziwei.palace.官祿"],
            baziMechanicZh: "十神標出你與外在要求／輸出的關係角色。",
            ziweiMechanicZh: "官祿宮是事業舞台；主星描述你在其上的氣質。",
            chartHandoff: ChartHandoff(
                glossaryKey: "ziwei.palace.官祿",
                chartSystem: .ziwei,
                highlight: .palace("官祿")
            )
        ),
        Card(
            themeId: .wealth,
            plainQuestionZh: "今天我想看：錢怎麼進來？",
            plainQuestionEn: "Today I want to see: how does money arrive?",
            baziPlainZh: "八字談財運，先看資源進來的節奏——正財像穩定流水，偏財像忽然湧來的機會。它不保證賺多少，只提醒你守規則或留彈性。",
            baziPlainEn: "BaZi frames wealth as resource rhythm — stable flow vs sudden openings. Not a profit promise; a pace cue.",
            ziweiPlainZh: "紫微用財帛宮標出金錢領域：主星說你怎麼對待資源，宮位說錢落在人生哪一格。兩邊合讀，較不易只看單一術語。",
            ziweiPlainEn: "Zi Wei maps money to the Wealth palace — stars for how you hold resources, palace for where they sit.",
            baziTermLabels: ["正財", "偏財"],
            ziweiTermLabels: ["財帛宮"],
            baziTermKeys: ["bazi.shishen"],
            ziweiTermKeys: ["ziwei.palace.財帛"],
            baziMechanicZh: "正財／偏財描述資源進來的不同節奏。",
            ziweiMechanicZh: "財帛宮是資源領域；主星描述你對錢的態度。",
            chartHandoff: ChartHandoff(
                glossaryKey: "ziwei.palace.財帛",
                chartSystem: .ziwei,
                highlight: .palace("財帛")
            )
        ),
        Card(
            themeId: .relationship,
            plainQuestionZh: "今天我想看：關係裡我站哪邊？",
            plainQuestionEn: "Today I want to see: where do I stand in relationship?",
            baziPlainZh: "八字談感情，常從日支與十神的互動讀節奏——誰靠近、誰推遠。這是關係天氣，不是終局判決或分數排名。",
            baziPlainEn: "BaZi reads relationship as timing between day pillar and ten gods — near or far. Weather, not a final score.",
            ziweiPlainZh: "紫微用夫妻宮標出親密關係領域：主星說互動氣質，對宮與三方補背景。同一段關係，可用節奏與領域兩種語言問。",
            ziweiPlainEn: "Zi Wei maps intimacy to the Spouse palace — stars for tone, partners for context. One bond, two dialects.",
            baziTermLabels: ["日支", "正官", "正財"],
            ziweiTermLabels: ["夫妻宮"],
            baziTermKeys: ["bazi.shishen"],
            ziweiTermKeys: ["ziwei.palace.夫妻"],
            baziMechanicZh: "日支與十神描述關係靠近／推遠的節奏。",
            ziweiMechanicZh: "夫妻宮是親密領域；主星描述互動氣質。",
            chartHandoff: ChartHandoff(
                glossaryKey: "ziwei.palace.夫妻",
                chartSystem: .ziwei,
                highlight: .palace("夫妻")
            )
        ),
        Card(
            themeId: .bodyMind,
            plainQuestionZh: "今天我想看：身體與心的節奏？",
            plainQuestionEn: "Today I want to see: body and mind pace?",
            baziPlainZh: "八字用日主與五行談身心節奏——哪種元素偏多、哪種偏少。這是自我照顧的提示，不是診斷或保證。",
            baziPlainEn: "BaZi reads body-mind via Day Master and five-element balance — a care cue, never a diagnosis.",
            ziweiPlainZh: "紫微用疾厄宮標出身心領域：主星說張力落點，宮位說該留意的生活角落。與八字節奏合讀，較完整。",
            ziweiPlainEn: "Zi Wei maps body-mind to the Health palace — stars for tension points, palace for the life corner to notice.",
            baziTermLabels: ["日主", "五行"],
            ziweiTermLabels: ["疾厄宮"],
            baziTermKeys: ["bazi.day_master", "bazi.wuxing"],
            ziweiTermKeys: ["ziwei.palace.疾厄"],
            baziMechanicZh: "日主與五行描述身心能量的節奏與偏向。",
            ziweiMechanicZh: "疾厄宮是身心領域；主星描述張力可能落點。",
            chartHandoff: ChartHandoff(
                glossaryKey: "ziwei.palace.疾厄",
                chartSystem: .ziwei,
                highlight: .palace("疾厄")
            )
        ),
    ]

    static func card(for themeId: ThemeId) -> Card? {
        catalog.first { $0.themeId == themeId }
    }

    static func card(forId raw: String) -> Card? {
        guard let id = ThemeId(rawValue: raw) else { return nil }
        return card(for: id)
    }

    // MARK: - Validation helpers

    static func containsBannedFragment(_ text: String) -> Bool {
        bannedFragments.contains { text.contains($0) }
    }

    static func isCopySafe(_ text: String) -> Bool {
        !containsBannedFragment(text)
    }

    /// Reuse NS-134 CJK-aware word count.
    static func wordCount(_ text: String) -> Int {
        ProgressiveExplain.wordCount(text)
    }

    static func panelWithinBudget(_ text: String) -> Bool {
        wordCount(text) <= maxWordsPerPanel
    }

    /// Catalog must stay finite and within free cap.
    static var isFiniteFreeCatalog: Bool {
        catalog.count == freeThemeCap
            && catalog.count == ThemeId.allCases.count
            && Set(catalog.map(\.themeId)) == Set(ThemeId.allCases)
    }

    // MARK: - Natal-tied 術語 (NS-134)

    /// Resolve 「在你的盤」 placement lines for expand — never dump full star lists.
    struct NatalTerms: Equatable, Sendable {
        let baziPlacementZh: String?
        let ziweiPlacementZh: String?
        let usedGenericFallback: Bool
    }

    /// Build natal-tied placement crumbs from dual chart + identity.
    ///
    /// Zi Wei: at most the palace name + up to two major stars.
    /// BaZi: day master (and optional soft 十神 crumb) — never a full dump.
    static func resolveNatalTerms(
        card: Card,
        dayMaster: String?,
        ziweiPalaces: [PalacePayload]?
    ) -> NatalTerms {
        var usedGeneric = false

        let baziPlacement: String? = {
            let dm = (dayMaster ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if dm.isEmpty {
                usedGeneric = true
                return nil
            }
            switch card.themeId {
            case .bodyMind:
                return "\(ProgressiveExplain.SoftCopy.placementPrefixZh)\(dm)"
            case .wealth:
                return "\(ProgressiveExplain.SoftCopy.placementPrefixZh)\(dm) · 看正財／偏財節奏"
            case .career:
                return "\(ProgressiveExplain.SoftCopy.placementPrefixZh)\(dm) · 看官殺／食傷節奏"
            case .relationship:
                return "\(ProgressiveExplain.SoftCopy.placementPrefixZh)\(dm) · 看日支與十神互動"
            }
        }()

        let ziweiPlacement: String? = {
            let palaceName = card.themeId.ziweiPalaceZh
            guard let palaces = ziweiPalaces,
                  let palace = palaces.first(where: { $0.name.contains(palaceName) })
            else {
                usedGeneric = true
                return nil
            }
            let majors = palace.stars.filter(\.isMajor).prefix(2).map(\.nameZh)
            if majors.isEmpty {
                return "\(ProgressiveExplain.SoftCopy.placementPrefixZh)\(palaceName)宮"
            }
            return "\(ProgressiveExplain.SoftCopy.placementPrefixZh)\(palaceName)：\(majors.joined(separator: "、"))"
        }()

        if baziPlacement == nil && ziweiPlacement == nil {
            usedGeneric = true
        }

        return NatalTerms(
            baziPlacementZh: baziPlacement,
            ziweiPlacementZh: ziweiPlacement,
            usedGenericFallback: usedGeneric
        )
    }

    /// ProgressiveExplain content for optional 「想學再說」 — dual panels already shown as 白話.
    static func progressiveContent(
        for card: Card,
        natal: NatalTerms
    ) -> ProgressiveExplain.Content {
        let plainBridge = SoftCopy.complementNoteZh
        var details: [ProgressiveExplain.TermDetail] = []

        let baziTerm = card.baziTermLabels.prefix(3).joined(separator: "／")
        details.append(
            ProgressiveExplain.TermDetail(
                system: .bazi,
                termZh: baziTerm.isEmpty ? "八字術語" : baziTerm,
                termEn: nil,
                mechanicZh: card.baziMechanicZh,
                mechanicEn: nil,
                placementZh: natal.baziPlacementZh
                    ?? (natal.usedGenericFallback
                        ? ProgressiveExplain.SoftCopy.placementPrefixZh + SoftCopy.genericPlacementZh
                        : nil),
                placementEn: nil,
                glossaryKey: card.baziTermKeys.first,
                exploreModuleId: card.themeId == .bodyMind ? "day_master_wuxing" : nil
            )
        )

        let ziweiTerm = card.ziweiTermLabels.prefix(2).joined(separator: "／")
        details.append(
            ProgressiveExplain.TermDetail(
                system: .ziwei,
                termZh: ziweiTerm.isEmpty ? "紫微術語" : ziweiTerm,
                termEn: nil,
                mechanicZh: card.ziweiMechanicZh,
                mechanicEn: nil,
                placementZh: natal.ziweiPlacementZh
                    ?? (natal.usedGenericFallback
                        ? ProgressiveExplain.SoftCopy.placementPrefixZh + SoftCopy.genericPlacementZh
                        : nil),
                placementEn: nil,
                glossaryKey: card.ziweiTermKeys.first,
                exploreModuleId: "palace_roles"
            )
        )

        return ProgressiveExplain.Content(
            id: "bridge.\(card.themeId.rawValue)",
            titleZh: "",
            titleEn: "",
            plainZh: ProgressiveExplain.clipPlain(plainBridge),
            plainEn: SoftCopy.complementNoteEn,
            termDetails: details,
            surface: "explore_bridge"
        )
    }

    // MARK: - Adjacent nudge (after explicit close)

    /// Optional one adjacent theme after the user closes a card — never autoplay.
    static func adjacentTheme(after themeId: ThemeId) -> ThemeId? {
        let all = ThemeId.allCases
        guard let idx = all.firstIndex(of: themeId) else { return nil }
        let next = all.index(after: idx)
        guard next < all.endIndex else { return nil }
        return all[next]
    }
}

// MARK: - Session (device-local, no XP)

/// Tracks which bridge themes were completed this install — finite literacy, not streaks.
enum DualThemeBridgeProgressStore {
    private static let completedKey = "explore.bridge.completedThemeIds"

    static func completedIds() -> Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: completedKey) ?? [])
    }

    static func markCompleted(_ themeId: DualThemeBridge.ThemeId) {
        var ids = completedIds()
        ids.insert(themeId.rawValue)
        UserDefaults.standard.set(Array(ids).sorted(), forKey: completedKey)
    }

    /// Test helper.
    static func reset() {
        UserDefaults.standard.removeObject(forKey: completedKey)
    }
}
