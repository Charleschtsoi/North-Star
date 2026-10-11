import XCTest
@testable import NorthStar

/// NS-64 — Daily 「今日一識」 micro-lesson curiosity loop.
@MainActor
final class DailyLessonTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        // Clear day-bound completion for fixture day keys used in tests.
        for key in ["2026-10-11", "2026-10-12", "fixture-day"] {
            UserDefaults.standard.removeObject(forKey: "northstar.dailyLesson.completed." + key)
        }
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    // MARK: - AC: linked to today's 干支 or 流日 star

    func testResolvesStemFromDayPillar() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Hong_Kong")!
        // Even day-of-year (2026-10-11 = 284) → prefer stem.
        let date = calendar.date(from: DateComponents(year: 2026, month: 10, day: 11))!
        XCTAssertEqual(calendar.ordinality(of: .day, in: .year, for: date)! % 2, 0)
        let lesson = DailyLessonLibrary.resolve(
            for: date,
            dayPillarLabel: "壬午",
            liuriMajorStars: ["紫微"],
            calendar: calendar
        )
        XCTAssertEqual(lesson.kind, .ganzhi)
        XCTAssertEqual(lesson.termZh, "壬")
        XCTAssertEqual(lesson.id, "stem.壬")
        XCTAssertEqual(lesson.glossaryKey, "bazi.ganzhi")
        XCTAssertEqual(lesson.dayKey, "2026-10-11")
    }

    func testResolvesStarFromLiuriPalaceOnOddDays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Hong_Kong")!
        // Odd day-of-year (2026-10-12 = 285) → prefer 流日 star when available.
        let date = calendar.date(from: DateComponents(year: 2026, month: 10, day: 12))!
        XCTAssertEqual(calendar.ordinality(of: .day, in: .year, for: date)! % 2, 1)
        let lesson = DailyLessonLibrary.resolve(
            for: date,
            dayPillarLabel: "甲子",
            liuriMajorStars: ["廉貞", "天府"],
            calendar: calendar
        )
        XCTAssertEqual(lesson.kind, .star)
        XCTAssertTrue(["廉貞", "天府"].contains(lesson.termZh))
        XCTAssertTrue(lesson.id.hasPrefix("star."))
        XCTAssertTrue(lesson.glossaryKey.hasPrefix("ziwei.star."))
    }

    // MARK: - AC: length ≤ ~120 繁中 + optional EN

    func testAllTemplateBodiesWithinBudget() {
        for pair in DailyLessonLibrary.allTemplatesBodyZh {
            XCTAssertLessThanOrEqual(
                pair.bodyZh.count,
                DailyLessonLibrary.maxBodyZhCharacters,
                "\(pair.id) body is \(pair.bodyZh.count) chars"
            )
            XCTAssertFalse(pair.bodyZh.isEmpty)
        }
    }

    func testResolvedLessonHasOptionalEnglish() {
        let lesson = DailyLessonLibrary.resolve(
            dayPillarLabel: "丙寅",
            liuriMajorStars: []
        )
        XCTAssertNotNil(lesson.bodyEn)
        XCTAssertFalse(lesson.bodyEn?.isEmpty == true)
        XCTAssertNotNil(lesson.termEn)
        XCTAssertTrue(lesson.isWithinLengthBudget)
    }

    // MARK: - AC: Learn more → Explore / glossary; one primary CTA; no video

    func testLearnMoreRoutesToExploreDeepLink() {
        XCTAssertEqual(DailyLessonLibrary.exploreDeepLink, AppTab.explore.deepLinkURL)
        XCTAssertEqual(AppTab.explore.deepLinkSlug, "explore")
        XCTAssertEqual(DailyLessonLibrary.learnMoreCTAZh, "學多一點")
        XCTAssertEqual(DailyLessonLibrary.primaryCTAZh, "讀完了")
        XCTAssertEqual(DailyLessonLibrary.cardTitleZh, "今日一識")
    }

    func testExactlyOnePrimaryCTALabelsAndNoVideoSurface() {
        XCTAssertEqual(DailyLessonKeys.primaryCTA, "daily_lesson.primary_cta")
        XCTAssertEqual(DailyLessonL10n.string(DailyLessonKeys.title), "今日一識")
        XCTAssertEqual(DailyLessonL10n.string(DailyLessonKeys.primaryCTA), "讀完了")
        XCTAssertEqual(DailyLessonL10n.string(DailyLessonKeys.learnMore), "學多一點")
        // No video surface keys — finite text lesson only.
        XCTAssertFalse(DailyLessonKeys.all.contains { $0.contains("video") })
        XCTAssertFalse(DailyLessonKeys.all.contains { $0.contains("autoplay") })
    }

    func testProgressStoreIsDayBoundAndFinite() {
        let dayKey = "fixture-day"
        XCTAssertFalse(DailyLessonProgressStore.isCompleted(dayKey: dayKey))
        DailyLessonProgressStore.markCompleted(dayKey: dayKey)
        XCTAssertTrue(DailyLessonProgressStore.isCompleted(dayKey: dayKey))
    }

    // MARK: - AC: Analytics

    func testAnalyticsDailyLessonOpenAndComplete() {
        AnalyticsService.shared.trackDailyLessonOpen(
            lessonId: "stem.甲",
            kind: DailyLessonAnchorKind.ganzhi.rawValue,
            term: "甲"
        )
        AnalyticsService.shared.trackDailyLessonComplete(
            lessonId: "stem.甲",
            kind: DailyLessonAnchorKind.ganzhi.rawValue,
            term: "甲"
        )
        XCTAssertEqual(AnalyticsEvent.dailyLessonOpen.rawValue, "daily_lesson_open")
        XCTAssertEqual(AnalyticsEvent.dailyLessonComplete.rawValue, "daily_lesson_complete")
        XCTAssertEqual(memory.count(of: .dailyLessonOpen), 1)
        XCTAssertEqual(memory.count(of: .dailyLessonComplete), 1)
        // Outside core funnel (retention companion).
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyLessonOpen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyLessonComplete))
    }

    // MARK: - Localization

    func testLocalizationKeysZhEn() {
        for key in DailyLessonKeys.all {
            let zh = DailyLessonL10n.string(key, language: .zhHant)
            let en = DailyLessonL10n.string(key, language: .en)
            XCTAssertFalse(zh.isEmpty, key)
            XCTAssertFalse(en.isEmpty, key)
            XCTAssertNotEqual(zh, key)
        }
        XCTAssertEqual(DailyLessonL10n.string(DailyLessonKeys.title, language: .zhHant), "今日一識")
        XCTAssertEqual(DailyLessonL10n.string(DailyLessonKeys.title, language: .en), "Today's insight")
    }
}
