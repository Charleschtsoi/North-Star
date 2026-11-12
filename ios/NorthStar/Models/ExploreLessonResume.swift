import Foundation

/// Mid-lesson step anchors for Explore path lessons (NS-106 / NS-107).
///
/// Maps to the finite sections already shown in ``ExploreLessonView``:
/// grounding → body → close → optional locate. Index 0 is the start of a lesson.
enum ExploreLessonStep: Int, CaseIterable, Equatable, Sendable {
    case grounding = 0
    case body = 1
    case close = 2
    /// Optional 「找找你的盤」 practice before 「學完了」 (NS-107).
    case locate = 3

    /// Highest valid step index for a path lesson.
    static var maxIndex: Int { ExploreLessonStep.locate.rawValue }

    /// Clamp an arbitrary index into the legal step range.
    static func clamped(_ index: Int) -> Int {
        min(max(index, 0), maxIndex)
    }

    /// ScrollViewReader anchor id for this step.
    var anchorId: String { "exploreLesson.step.\(rawValue)" }
}

/// Single in-progress Explore lesson cursor (NS-106).
///
/// At most one pointer exists app-wide — opening another lesson overwrites.
/// Never a multi-item unfinished queue or red-dot badge count.
struct ExploreLessonResumeCursor: Equatable, Sendable, Codable {
    /// ``ExplorePathModuleId/rawValue``.
    let lessonId: String
    /// Zero-based step within the lesson (grounding / body / close).
    let stepIndex: Int
    /// Optional vertical scroll offset (points) when leaving mid-step.
    let scrollOffset: Double

    var moduleId: ExplorePathModuleId? {
        ExplorePathModuleId(rawValue: lessonId)
    }

    init(lessonId: String, stepIndex: Int, scrollOffset: Double = 0) {
        self.lessonId = lessonId
        self.stepIndex = ExploreLessonStep.clamped(stepIndex)
        self.scrollOffset = max(scrollOffset, 0)
    }

    init(moduleId: ExplorePathModuleId, stepIndex: Int, scrollOffset: Double = 0) {
        self.init(lessonId: moduleId.rawValue, stepIndex: stepIndex, scrollOffset: scrollOffset)
    }
}

/// Localization keys for Explore mid-lesson resume chrome (NS-106).
enum ExploreLessonResumeKeys {
    static let headline = "explore_resume.headline"
    static let supporting = "explore_resume.supporting"
    static let primaryCTA = "explore_resume.primary_cta"
    static let restartCTA = "explore_resume.restart_cta"
    static let discardCTA = "explore_resume.discard_cta"

    static let all: [String] = [
        headline, supporting, primaryCTA, restartCTA, discardCTA,
    ]
}

/// 繁中 primary / EN secondary strings for 「接著上次」 (NS-106).
enum ExploreLessonResumeL10n {
    private static let zhHant: [String: String] = [
        ExploreLessonResumeKeys.headline: "接著學",
        ExploreLessonResumeKeys.supporting: "停在你離開的那一小步——想繼續就從那裡走。",
        ExploreLessonResumeKeys.primaryCTA: "接著上次",
        ExploreLessonResumeKeys.restartCTA: "從頭再看",
        ExploreLessonResumeKeys.discardCTA: "不繼續了",
    ]

    private static let en: [String: String] = [
        ExploreLessonResumeKeys.headline: "Continue learning",
        ExploreLessonResumeKeys.supporting: "Pick up the small step you left — no restart wall.",
        ExploreLessonResumeKeys.primaryCTA: "Continue",
        ExploreLessonResumeKeys.restartCTA: "Start over",
        ExploreLessonResumeKeys.discardCTA: "Not continuing",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }
}

/// Local persistence for at-most-one mid-lesson resume cursor (NS-106).
///
/// Cleared on 「學完了」 or explicit 「不繼續了」. Never auto-expires into FOMO.
enum ExploreLessonResumeStore {
    private static let cursorKey = "northstar.exploreLesson.inProgressCursor"

    /// Banned guilt / casino / paywall fragments on resume chrome.
    static let bannedFragments: [String] = [
        "你還有",
        "未完成",
        "未讀",
        "紅點",
        "連續打卡",
        "錯過就",
        "大凶",
        "升級解鎖",
        "付費才能",
        "leaderboard",
        "streak",
        "XP",
    ]

    static func isCopySafe(_ text: String) -> Bool {
        !bannedFragments.contains { text.contains($0) }
    }

    /// Current in-progress cursor, if any.
    static func cursor(defaults: UserDefaults = .standard) -> ExploreLessonResumeCursor? {
        guard let data = defaults.data(forKey: cursorKey) else { return nil }
        return try? JSONDecoder().decode(ExploreLessonResumeCursor.self, from: data)
    }

    static func hasInProgress(defaults: UserDefaults = .standard) -> Bool {
        cursor(defaults: defaults) != nil
    }

    /// Persist / overwrite the single resume pointer (latest lesson only).
    static func save(
        _ cursor: ExploreLessonResumeCursor,
        defaults: UserDefaults = .standard
    ) {
        let clamped = ExploreLessonResumeCursor(
            lessonId: cursor.lessonId,
            stepIndex: cursor.stepIndex,
            scrollOffset: cursor.scrollOffset
        )
        guard let data = try? JSONEncoder().encode(clamped) else { return }
        defaults.set(data, forKey: cursorKey)
    }

    /// Convenience save from module + step.
    static func save(
        moduleId: ExplorePathModuleId,
        stepIndex: Int,
        scrollOffset: Double = 0,
        defaults: UserDefaults = .standard
    ) {
        save(
            ExploreLessonResumeCursor(
                moduleId: moduleId,
                stepIndex: stepIndex,
                scrollOffset: scrollOffset
            ),
            defaults: defaults
        )
    }

    /// Clear cursor (「學完了」 or 「不繼續了」).
    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: cursorKey)
    }

    /// Explicit discard alias — never a FOMO countdown.
    static func discard(defaults: UserDefaults = .standard) {
        clear(defaults: defaults)
    }

    /// Reset step to 0 for the same module (「從頭再看」) — keeps in-progress until leave/complete.
    static func resetStepToStart(
        moduleId: ExplorePathModuleId,
        defaults: UserDefaults = .standard
    ) {
        save(moduleId: moduleId, stepIndex: 0, scrollOffset: 0, defaults: defaults)
    }

    /// Reset store (tests).
    static func reset(defaults: UserDefaults = .standard) {
        clear(defaults: defaults)
    }
}

/// Presentation helpers when an Explore resume cursor exists (NS-106).
enum ExploreLessonResumeBuilder {
    /// Build landing-style content that prefers resume over suggested unlock.
    static func makeLandingContent(
        identity: DualIdentitySummary?,
        baseVariant: ExploreLandingVariant,
        cursor: ExploreLessonResumeCursor,
        language: AppPreferencesStore.Language = .zhHant
    ) -> ExploreLandingContent {
        let identityLine = identity?.summary
            ?? DualIdentitySummary.productSpecExample
        let moduleId = cursor.moduleId ?? .twelvePalaces
        return ExploreLandingContent(
            variant: baseVariant,
            identityZh: identityLine,
            headlineZh: ExploreLessonResumeL10n.string(ExploreLessonResumeKeys.headline, language: .zhHant),
            headlineEn: ExploreLessonResumeL10n.string(ExploreLessonResumeKeys.headline, language: .en),
            supportingZh: ExploreLessonResumeL10n.string(ExploreLessonResumeKeys.supporting, language: .zhHant),
            supportingEn: ExploreLessonResumeL10n.string(ExploreLessonResumeKeys.supporting, language: .en),
            primaryCTAZh: ExploreLessonResumeL10n.string(ExploreLessonResumeKeys.primaryCTA, language: .zhHant),
            primaryCTAEn: ExploreLessonResumeL10n.string(ExploreLessonResumeKeys.primaryCTA, language: .en),
            secondaryCTAZh: ExploreLessonResumeL10n.string(ExploreLessonResumeKeys.restartCTA, language: .zhHant),
            secondaryCTAEn: ExploreLessonResumeL10n.string(ExploreLessonResumeKeys.restartCTA, language: .en),
            suggestedModuleId: moduleId,
            resumeCursor: cursor,
            discardCTAZh: ExploreLessonResumeL10n.string(ExploreLessonResumeKeys.discardCTA, language: .zhHant),
            discardCTAEn: ExploreLessonResumeL10n.string(ExploreLessonResumeKeys.discardCTA, language: .en)
        )
    }
}
