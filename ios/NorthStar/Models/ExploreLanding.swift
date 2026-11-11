import Foundation

/// Explore first-open landing variants (NS-94).
///
/// First viewport is one composition: identity + one headline + one sentence + one CTA.
/// Never a glossary dump, trending feed, or casino progress ring.
enum ExploreLandingVariant: Equatable, Sendable {
    /// `explore_lessons_completed == 0` and user has not dismissed.
    case firstRun
    /// First-run secondary 「稍後再說」 — calm stub, still no feed.
    case dismissedStub
    /// After ≥1 lesson complete — quiet path progress (suggested + completed).
    case pathProgress
}

/// Bilingual chrome for Explore 「從你的盤開始」 landing (NS-94).
enum ExploreLandingKeys {
    static let headline = "explore_landing.headline"
    static let supporting = "explore_landing.supporting"
    static let primaryCTA = "explore_landing.primary_cta"
    static let secondaryCTA = "explore_landing.secondary_cta"
    static let stubHeadline = "explore_landing.stub_headline"
    static let stubBody = "explore_landing.stub_body"
    static let stubCTA = "explore_landing.stub_cta"
    static let progressTitle = "explore_landing.progress_title"
    static let progressSubtitle = "explore_landing.progress_subtitle"
    static let completedSection = "explore_landing.completed_section"

    static let all: [String] = [
        headline, supporting, primaryCTA, secondaryCTA,
        stubHeadline, stubBody, stubCTA,
        progressTitle, progressSubtitle, completedSection,
    ]
}

/// 繁中 primary / EN secondary strings for the Explore landing (NS-94).
enum ExploreLandingL10n {
    private static let zhHant: [String: String] = [
        ExploreLandingKeys.headline: "從你的盤開始",
        ExploreLandingKeys.supporting: "用自己的日主·命宮，先學這一小層就好。",
        ExploreLandingKeys.primaryCTA: "學這一小步",
        ExploreLandingKeys.secondaryCTA: "稍後再說",
        ExploreLandingKeys.stubHeadline: "探索還在",
        ExploreLandingKeys.stubBody: "想學自己的盤時再回來。沒有未讀清單，也不催你連續打卡。",
        ExploreLandingKeys.stubCTA: "開始這一小步",
        ExploreLandingKeys.progressTitle: "循序命理學堂",
        ExploreLandingKeys.progressSubtitle: "今日可學的一小步",
        ExploreLandingKeys.completedSection: "已學 · 可再讀",
    ]

    private static let en: [String: String] = [
        ExploreLandingKeys.headline: "Start from your chart",
        ExploreLandingKeys.supporting: "One small layer on your Day Master · Life Palace — that's enough.",
        ExploreLandingKeys.primaryCTA: "Start this step",
        ExploreLandingKeys.secondaryCTA: "Maybe later",
        ExploreLandingKeys.stubHeadline: "Explore is here",
        ExploreLandingKeys.stubBody: "Come back when you want to learn your chart. No unread pile, no streak guilt.",
        ExploreLandingKeys.stubCTA: "Start this step",
        ExploreLandingKeys.progressTitle: "Layered academy",
        ExploreLandingKeys.progressSubtitle: "Today's small step",
        ExploreLandingKeys.completedSection: "Learned · re-readable",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }
}

/// Presentation model for Explore anti-feed landing (NS-94 / NS-106 resume).
struct ExploreLandingContent: Equatable, Sendable {
    let variant: ExploreLandingVariant
    /// 日主·命宮 identity line (NS-63 / DualIdentitySummary).
    let identityZh: String
    let headlineZh: String
    let headlineEn: String
    let supportingZh: String
    let supportingEn: String
    let primaryCTAZh: String
    let primaryCTAEn: String
    let secondaryCTAZh: String?
    let secondaryCTAEn: String?
    /// Suggested NS-68 module for the primary CTA (nil when path exhausted).
    let suggestedModuleId: ExplorePathModuleId?
    /// Mid-lesson resume cursor when 「接著上次」 should lead (NS-106).
    let resumeCursor: ExploreLessonResumeCursor?
    /// Optional 「不繼續了」 discard label when resume is active (NS-106).
    let discardCTAZh: String?
    let discardCTAEn: String?

    var showsResume: Bool { resumeCursor != nil }

    init(
        variant: ExploreLandingVariant,
        identityZh: String,
        headlineZh: String,
        headlineEn: String,
        supportingZh: String,
        supportingEn: String,
        primaryCTAZh: String,
        primaryCTAEn: String,
        secondaryCTAZh: String?,
        secondaryCTAEn: String?,
        suggestedModuleId: ExplorePathModuleId?,
        resumeCursor: ExploreLessonResumeCursor? = nil,
        discardCTAZh: String? = nil,
        discardCTAEn: String? = nil
    ) {
        self.variant = variant
        self.identityZh = identityZh
        self.headlineZh = headlineZh
        self.headlineEn = headlineEn
        self.supportingZh = supportingZh
        self.supportingEn = supportingEn
        self.primaryCTAZh = primaryCTAZh
        self.primaryCTAEn = primaryCTAEn
        self.secondaryCTAZh = secondaryCTAZh
        self.secondaryCTAEn = secondaryCTAEn
        self.suggestedModuleId = suggestedModuleId
        self.resumeCursor = resumeCursor
        self.discardCTAZh = discardCTAZh
        self.discardCTAEn = discardCTAEn
    }
}

/// Builds landing copy + resolves which Explore surface to show (NS-94).
enum ExploreLandingBuilder {
    /// Banned FOMO / streak / marketplace fragments on this tab's landing.
    static let bannedFragments: [String] = [
        "別人學了",
        "大家都在學",
        "排行榜",
        "連續打卡",
        "錯過就沒了",
        "未讀課程",
        "你還有 3 課未完成",
        "大凶",
        "算命師",
        "加購",
        "開運商品",
        "trending",
        "leaderboard",
    ]

    /// Surfaces never allowed as the Explore first-open hero (MVP / Phase-2 engagement).
    static let bannedHeroSurfaces: [String] = [
        "infinite_feed",
        "community_trending",
        "glossary_index_dump",
        "leaderboard",
        "superstition_marketplace",
        "casino_progress_ring",
        "fomo_others_learned",
    ]

    static func isCopySafe(_ text: String) -> Bool {
        !bannedFragments.contains { text.contains($0) }
    }

    /// Count of finished Explore path lessons (`explore_lessons_completed`).
    static func lessonsCompleted(defaults: UserDefaults = .standard) -> Int {
        ExplorePathProgressStore.completedIds(defaults: defaults).count
    }

    /// Resolve which landing variant to show.
    static func variant(
        defaults: UserDefaults = .standard
    ) -> ExploreLandingVariant {
        let completed = lessonsCompleted(defaults: defaults)
        if completed > 0 {
            return .pathProgress
        }
        if ExploreLandingDismissStore.isDismissed(defaults: defaults) {
            return .dismissedStub
        }
        return .firstRun
    }

    /// Build presentation content for the active variant.
    ///
    /// When a mid-lesson resume cursor exists (NS-106), prefer 「接著上次」 over
    /// the suggested unlock CTA — one composition, no unfinished queue.
    static func make(
        identity: DualIdentitySummary?,
        language: AppPreferencesStore.Language = .zhHant,
        defaults: UserDefaults = .standard
    ) -> ExploreLandingContent {
        let v = variant(defaults: defaults)
        if let cursor = ExploreLessonResumeStore.cursor(defaults: defaults),
           cursor.moduleId != nil {
            return ExploreLessonResumeBuilder.makeLandingContent(
                identity: identity,
                baseVariant: v,
                cursor: cursor,
                language: language
            )
        }
        let identityLine = identity?.summary
            ?? DualIdentitySummary.productSpecExample
        let suggested = ExplorePathProgressStore.suggestedModule(defaults: defaults)

        switch v {
        case .firstRun:
            return ExploreLandingContent(
                variant: .firstRun,
                identityZh: identityLine,
                headlineZh: ExploreLandingL10n.string(ExploreLandingKeys.headline, language: .zhHant),
                headlineEn: ExploreLandingL10n.string(ExploreLandingKeys.headline, language: .en),
                supportingZh: ExploreLandingL10n.string(ExploreLandingKeys.supporting, language: .zhHant),
                supportingEn: ExploreLandingL10n.string(ExploreLandingKeys.supporting, language: .en),
                primaryCTAZh: ExploreLandingL10n.string(ExploreLandingKeys.primaryCTA, language: .zhHant),
                primaryCTAEn: ExploreLandingL10n.string(ExploreLandingKeys.primaryCTA, language: .en),
                secondaryCTAZh: ExploreLandingL10n.string(ExploreLandingKeys.secondaryCTA, language: .zhHant),
                secondaryCTAEn: ExploreLandingL10n.string(ExploreLandingKeys.secondaryCTA, language: .en),
                suggestedModuleId: suggested ?? .twelvePalaces
            )
        case .dismissedStub:
            return ExploreLandingContent(
                variant: .dismissedStub,
                identityZh: identityLine,
                headlineZh: ExploreLandingL10n.string(ExploreLandingKeys.stubHeadline, language: .zhHant),
                headlineEn: ExploreLandingL10n.string(ExploreLandingKeys.stubHeadline, language: .en),
                supportingZh: ExploreLandingL10n.string(ExploreLandingKeys.stubBody, language: .zhHant),
                supportingEn: ExploreLandingL10n.string(ExploreLandingKeys.stubBody, language: .en),
                primaryCTAZh: ExploreLandingL10n.string(ExploreLandingKeys.stubCTA, language: .zhHant),
                primaryCTAEn: ExploreLandingL10n.string(ExploreLandingKeys.stubCTA, language: .en),
                secondaryCTAZh: nil,
                secondaryCTAEn: nil,
                suggestedModuleId: suggested ?? .twelvePalaces
            )
        case .pathProgress:
            return ExploreLandingContent(
                variant: .pathProgress,
                identityZh: identityLine,
                headlineZh: ExploreLandingL10n.string(ExploreLandingKeys.progressTitle, language: .zhHant),
                headlineEn: ExploreLandingL10n.string(ExploreLandingKeys.progressTitle, language: .en),
                supportingZh: ExploreLandingL10n.string(ExploreLandingKeys.progressSubtitle, language: .zhHant),
                supportingEn: ExploreLandingL10n.string(ExploreLandingKeys.progressSubtitle, language: .en),
                primaryCTAZh: ExploreLandingL10n.string(ExploreLandingKeys.primaryCTA, language: .zhHant),
                primaryCTAEn: ExploreLandingL10n.string(ExploreLandingKeys.primaryCTA, language: .en),
                secondaryCTAZh: nil,
                secondaryCTAEn: nil,
                suggestedModuleId: suggested
            )
        }
    }

    /// Localized discard CTA when resume is active (NS-106).
    static func discardCTA(for content: ExploreLandingContent, language: AppPreferencesStore.Language) -> String? {
        guard let zh = content.discardCTAZh else { return nil }
        return language == .en ? (content.discardCTAEn ?? zh) : zh
    }

    /// Localized headline for a given language preference.
    static func headline(for content: ExploreLandingContent, language: AppPreferencesStore.Language) -> String {
        language == .en ? content.headlineEn : content.headlineZh
    }

    static func supporting(for content: ExploreLandingContent, language: AppPreferencesStore.Language) -> String {
        language == .en ? content.supportingEn : content.supportingZh
    }

    static func primaryCTA(for content: ExploreLandingContent, language: AppPreferencesStore.Language) -> String {
        language == .en ? content.primaryCTAEn : content.primaryCTAZh
    }

    static func secondaryCTA(for content: ExploreLandingContent, language: AppPreferencesStore.Language) -> String? {
        guard let zh = content.secondaryCTAZh else { return nil }
        return language == .en ? (content.secondaryCTAEn ?? zh) : zh
    }
}

/// Persists first-run 「稍後再說」 dismiss without guilt streaks (NS-94).
enum ExploreLandingDismissStore {
    private static let dismissedKey = "northstar.exploreLanding.dismissed"

    static func isDismissed(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: dismissedKey)
    }

    static func markDismissed(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: dismissedKey)
    }

    static func clearDismissed(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: dismissedKey)
    }

    /// Reset (tests).
    static func reset(defaults: UserDefaults = .standard) {
        clearDismissed(defaults: defaults)
    }
}
