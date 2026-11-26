import Foundation

/// Post-lesson 「下一個好奇」 adjacent nudge (NS-121).
///
/// After 「學完了」, surface at most one chart-linked teaser toward the next
/// NS-68 path lesson — bookmark for tomorrow, never auto-start. No XP / streak /
/// unread queue. Falls back to a warm 「明天見」 when no distinctive placement maps.
enum ExploreNextCuriosityKind: String, Equatable, Sendable {
    /// Personalized placement teaser + 「明天來看看」 bookmark CTA.
    case adjacent
    /// Warm close with no forced recommendation.
    case farewell
}

/// One finite post-completion nudge card.
struct ExploreNextCuriosityNudge: Equatable, Sendable {
    /// Lesson the user just finished.
    let completedLessonId: ExplorePathModuleId
    /// Next path module to bookmark (nil for farewell / path complete).
    let nextLessonId: ExplorePathModuleId?
    let kind: ExploreNextCuriosityKind
    /// Placement key used for personalization (e.g. `month_pillar`, `ming_gong`).
    let placementKey: String?
    /// Display label for the placement (繁中).
    let placementLabelZh: String?
    let teaserZh: String
    let teaserEn: String
    /// Primary CTA — bookmark for adjacent; dismiss-equivalent for farewell.
    let ctaZh: String
    let ctaEn: String

    func teaser(language: AppPreferencesStore.Language) -> String {
        language == .en ? teaserEn : teaserZh
    }

    func cta(language: AppPreferencesStore.Language) -> String {
        language == .en ? ctaEn : ctaZh
    }

    var offersBookmark: Bool {
        kind == .adjacent && nextLessonId != nil
    }
}

/// Localization keys for 「下一個好奇」 chrome (NS-121).
enum ExploreNextCuriosityKeys {
    static let headline = "explore_curiosity.headline"
    static let dismiss = "explore_curiosity.dismiss"
    static let bookmarkCTA = "explore_curiosity.bookmark_cta"
    static let farewellCTA = "explore_curiosity.farewell_cta"
    static let bookmarkedHint = "explore_curiosity.bookmarked_hint"

    static let all: [String] = [
        headline, dismiss, bookmarkCTA, farewellCTA, bookmarkedHint,
    ]
}

/// Bilingual chrome — 繁中 primary; no streak / FOMO / XP language.
enum ExploreNextCuriosityL10n {
    private static let zhHant: [String: String] = [
        ExploreNextCuriosityKeys.headline: "下一個好奇",
        ExploreNextCuriosityKeys.dismiss: "先這樣就好",
        ExploreNextCuriosityKeys.bookmarkCTA: "明天來看看",
        ExploreNextCuriosityKeys.farewellCTA: "明天見",
        ExploreNextCuriosityKeys.bookmarkedHint: "已記下——明天再來也不遲。",
    ]

    private static let en: [String: String] = [
        ExploreNextCuriosityKeys.headline: "One more curiosity",
        ExploreNextCuriosityKeys.dismiss: "This is enough",
        ExploreNextCuriosityKeys.bookmarkCTA: "Look tomorrow",
        ExploreNextCuriosityKeys.farewellCTA: "See you tomorrow",
        ExploreNextCuriosityKeys.bookmarkedHint: "Saved — come back tomorrow when you like.",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }
}

/// Fragments banned from curiosity copy (guilt / streak / gamification).
enum ExploreNextCuriosityCopy {
    static let bannedFragments: [String] = [
        "連續打卡", "錯過就沒了", "未讀", "你還有", "XP", "streak",
        "排行榜", "領袖榜", "升級解鎖", "付費才能", "大凶", "保證",
        "倒數", "countdown", "leaderboard",
    ]

    static func isSafe(_ text: String) -> Bool {
        !bannedFragments.contains { text.localizedCaseInsensitiveContains($0) }
    }
}

/// Local `next_lesson_bookmark` + per-lesson resolve gate (NS-121).
///
/// At most one bookmark; at most one nudge resolve per completed lesson.
/// Never auto-expires into FOMO — user clears by completing, dismissing, or reset.
enum ExploreNextCuriosityStore {
    static let bookmarkKey = "northstar.explorePath.nextLessonBookmark"
    private static let resolvedKey = "northstar.explorePath.curiosityResolvedIds"

    /// Bookmarked module for tomorrow's suggested step (single pointer).
    static func bookmarkedModuleId(defaults: UserDefaults = .standard) -> ExplorePathModuleId? {
        guard let raw = defaults.string(forKey: bookmarkKey) else { return nil }
        return ExplorePathModuleId(rawValue: raw)
    }

    /// Write tomorrow bookmark — overwrites any prior single bookmark.
    static func bookmark(
        _ id: ExplorePathModuleId,
        defaults: UserDefaults = .standard
    ) {
        defaults.set(id.rawValue, forKey: bookmarkKey)
    }

    static func clearBookmark(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: bookmarkKey)
    }

    /// Whether this completed lesson already had its one nudge resolved.
    static func wasResolved(
        _ id: ExplorePathModuleId,
        defaults: UserDefaults = .standard
    ) -> Bool {
        resolvedIds(defaults: defaults).contains(id.rawValue)
    }

    /// Mark nudge resolved (bookmark tap or dismiss) — max one per lesson.
    static func markResolved(
        _ id: ExplorePathModuleId,
        defaults: UserDefaults = .standard
    ) {
        var ids = resolvedIds(defaults: defaults)
        ids.insert(id.rawValue)
        defaults.set(Array(ids).sorted(), forKey: resolvedKey)
    }

    private static func resolvedIds(defaults: UserDefaults) -> Set<String> {
        Set(defaults.stringArray(forKey: resolvedKey) ?? [])
    }

    /// Clear bookmark when the bookmarked lesson is completed.
    static func clearBookmarkIfCompleted(
        _ id: ExplorePathModuleId,
        defaults: UserDefaults = .standard
    ) {
        if bookmarkedModuleId(defaults: defaults) == id {
            clearBookmark(defaults: defaults)
        }
    }

    /// Reset store (tests).
    static func reset(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: bookmarkKey)
        defaults.removeObject(forKey: resolvedKey)
    }
}

/// Build the single post-lesson nudge from chart facts + path order (NS-121).
enum ExploreNextCuriosityBuilder {
    /// Next module in the fixed NS-68 path, if any.
    static func nextModule(after completed: ExplorePathModuleId) -> ExplorePathModuleId? {
        let all = ExplorePathModuleId.allCases
        guard let idx = all.firstIndex(of: completed), idx + 1 < all.count else {
            return nil
        }
        return all[idx + 1]
    }

    /// Compose adjacent teaser or farewell — never forced generic recommendation.
    static func make(
        after completed: ExplorePathModuleId,
        facts: ExploreChartFacts
    ) -> ExploreNextCuriosityNudge {
        guard let next = nextModule(after: completed) else {
            return farewell(after: completed, next: nil)
        }
        if let adjacent = adjacentNudge(after: completed, next: next, facts: facts) {
            return adjacent
        }
        return farewell(after: completed, next: next)
    }

    private static func adjacentNudge(
        after completed: ExplorePathModuleId,
        next: ExplorePathModuleId,
        facts: ExploreChartFacts
    ) -> ExploreNextCuriosityNudge? {
        switch completed {
        case .twelvePalaces:
            // Next: 十四主星 — anchor on 命宮主星 when distinctive.
            let ming = facts.mingGongLabel
            guard facts.hasMingGongStars else { return nil }
            return ExploreNextCuriosityNudge(
                completedLessonId: completed,
                nextLessonId: next,
                kind: .adjacent,
                placementKey: "ming_gong",
                placementLabelZh: ming,
                teaserZh: "你的命宮「\(ming)」也很有趣 — 主星音色下一層再慢慢認。",
                teaserEn: "Your 命宮 「\(ming)」 is worth a closer look — major-star tone can wait for tomorrow.",
                ctaZh: ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.bookmarkCTA, language: .zhHant),
                ctaEn: ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.bookmarkCTA, language: .en)
            )

        case .fourteenStars:
            // Next: 日主與五行.
            let dm = facts.dayMaster.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !dm.isEmpty else { return nil }
            return ExploreNextCuriosityNudge(
                completedLessonId: completed,
                nextLessonId: next,
                kind: .adjacent,
                placementKey: "day_master",
                placementLabelZh: dm,
                teaserZh: "你的日主「\(dm)」也很有趣 — 五行節奏下一層再看。",
                teaserEn: "Your Day Master 「\(dm)」 is a natural next curiosity — five-element rhythm can wait.",
                ctaZh: ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.bookmarkCTA, language: .zhHant),
                ctaEn: ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.bookmarkCTA, language: .en)
            )

        case .dayMasterWuxing:
            // Next: 四化 — prefer distinctive 月柱; else dual 日主·命宮 bridge.
            let month = facts.monthPillar.trimmingCharacters(in: .whitespacesAndNewlines)
            if !month.isEmpty {
                return ExploreNextCuriosityNudge(
                    completedLessonId: completed,
                    nextLessonId: next,
                    kind: .adjacent,
                    placementKey: "month_pillar",
                    placementLabelZh: month,
                    teaserZh: "你的月柱「\(month)」也很有趣 — 四化會從這張盤輕輕飛動。",
                    teaserEn: "Your month pillar 「\(month)」 is a gentle bridge — 四化 can wait until tomorrow.",
                    ctaZh: ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.bookmarkCTA, language: .zhHant),
                    ctaEn: ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.bookmarkCTA, language: .en)
                )
            }
            let dm = facts.dayMaster.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !dm.isEmpty else { return nil }
            let ming = facts.hasMingGongStars ? facts.mingGongLabel : ""
            let bridge = ming.isEmpty ? dm : "\(dm) · \(ming)"
            return ExploreNextCuriosityNudge(
                completedLessonId: completed,
                nextLessonId: next,
                kind: .adjacent,
                placementKey: "dual_identity",
                placementLabelZh: bridge,
                teaserZh: "「\(bridge)」也很有趣 — 四化是飛動標註，明天再輕輕認。",
                teaserEn: "「\(bridge)」 is a natural next curiosity — 四化 notes can wait for tomorrow.",
                ctaZh: ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.bookmarkCTA, language: .zhHant),
                ctaEn: ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.bookmarkCTA, language: .en)
            )

        case .sihuaIntro:
            // Path complete — farewell only.
            return nil
        }
    }

    private static func farewell(
        after completed: ExplorePathModuleId,
        next: ExplorePathModuleId?
    ) -> ExploreNextCuriosityNudge {
        ExploreNextCuriosityNudge(
            completedLessonId: completed,
            nextLessonId: next,
            kind: .farewell,
            placementKey: nil,
            placementLabelZh: nil,
            teaserZh: "明天見，繼續你的命理之旅。",
            teaserEn: "See you tomorrow — continue your chart journey when you like.",
            ctaZh: ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.farewellCTA, language: .zhHant),
            ctaEn: ExploreNextCuriosityL10n.string(ExploreNextCuriosityKeys.farewellCTA, language: .en)
        )
    }
}
