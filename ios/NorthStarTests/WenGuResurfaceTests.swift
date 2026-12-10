import XCTest
@testable import NorthStar

/// NS-135 — Explore 「溫故」 soft resurfacing when a learned term reappears.
final class WenGuResurfaceTests: XCTestCase {

    private var defaults: UserDefaults!
    private var suite: String!

    override func setUp() {
        super.setUp()
        suite = "northstar.tests.wengu.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
        LearnedTermStore.reset(defaults: defaults)
        WenGuResurfaceStore.reset(defaults: defaults)
    }

    override func tearDown() {
        if let suite {
            defaults?.removePersistentDomain(forName: suite)
        }
        defaults = nil
        suite = nil
        super.tearDown()
    }

    // MARK: - AC: learned_term_ids from learning events

    func testMarkLearnedStoresStableTermIds() {
        LearnedTermStore.markLearned("ziwei.sihua.化忌", defaults: defaults)
        LearnedTermStore.markLearned("bazi.day_master", defaults: defaults)
        LearnedTermStore.markLearned("ziwei.sihua.化忌", defaults: defaults) // idempotent
        let ids = LearnedTermStore.learnedIds(defaults: defaults)
        XCTAssertEqual(ids, Set(["ziwei.sihua.化忌", "bazi.day_master"]))
        XCTAssertTrue(LearnedTermStore.isLearned("ziwei.sihua.化忌", defaults: defaults))
    }

    func testLocateTargetMapsToGlossaryTermId() {
        XCTAssertEqual(
            LearnedTermStore.termIdForLocate(targetKey: "ming_gong", moduleGlossaryKey: "ziwei.twelve_palaces"),
            "ziwei.palace.命宮"
        )
        XCTAssertEqual(
            LearnedTermStore.termIdForLocate(targetKey: "day_master", moduleGlossaryKey: "bazi.wuxing"),
            "bazi.day_master"
        )
        XCTAssertEqual(
            LearnedTermStore.termIdForLocate(targetKey: "sihua", moduleGlossaryKey: "ziwei.sihua"),
            "ziwei.sihua"
        )
    }

    // MARK: - AC: intersect today → at most one day-bound chip

    func testResolveReturnsOneIntersectionCandidate() {
        LearnedTermStore.markLearned("ziwei.sihua.化忌", defaults: defaults)
        LearnedTermStore.markLearned("bazi.day_master", defaults: defaults)
        let candidate = WenGuResurfaceResolver.resolve(
            todayTermIds: ["ziwei.sihua.化忌", "bazi.day_master"],
            dayKey: "2026-12-10",
            defaults: defaults
        )
        XCTAssertEqual(candidate?.termId, "ziwei.sihua.化忌")
        XCTAssertEqual(WenGuResurface.SoftCopy.chipZh, "溫故 · 你學過")
        XCTAssertLessThanOrEqual(
            WenGuResurface.wordCount(candidate?.plainZh ?? ""),
            WenGuResurface.maxPlainWords
        )
    }

    func testResolveReturnsNilWhenNoIntersection() {
        LearnedTermStore.markLearned("ziwei.star.廉貞", defaults: defaults)
        let candidate = WenGuResurfaceResolver.resolve(
            todayTermIds: ["ziwei.sihua.化忌", "bazi.day_master"],
            dayKey: "2026-12-10",
            defaults: defaults
        )
        XCTAssertNil(candidate)
    }

    func testCommitSurfaceRePaintsSameTermAndNeverStacks() {
        LearnedTermStore.markLearned("ziwei.sihua.化忌", defaults: defaults)
        LearnedTermStore.markLearned("bazi.day_master", defaults: defaults)
        let first = WenGuResurfaceResolver.resolve(
            todayTermIds: ["ziwei.sihua.化忌", "bazi.day_master"],
            dayKey: "2026-12-10",
            defaults: defaults
        )
        XCTAssertNotNil(first)
        WenGuResurfaceResolver.commitSurface(first!, dayKey: "2026-12-10", defaults: defaults)

        let again = WenGuResurfaceResolver.resolve(
            todayTermIds: ["bazi.day_master", "ziwei.sihua.化忌"],
            dayKey: "2026-12-10",
            defaults: defaults
        )
        XCTAssertEqual(again?.termId, "ziwei.sihua.化忌")
    }

    // MARK: - AC: frequency caps — open today suppresses

    func testOpenTodaySuppressesFurtherSurface() {
        LearnedTermStore.markLearned("ziwei.sihua.化忌", defaults: defaults)
        WenGuResurfaceStore.markOpened(
            dayKey: "2026-12-10",
            termId: "ziwei.sihua.化忌",
            defaults: defaults
        )
        let candidate = WenGuResurfaceResolver.resolve(
            todayTermIds: ["ziwei.sihua.化忌"],
            dayKey: "2026-12-10",
            defaults: defaults
        )
        XCTAssertNil(candidate)
    }

    // MARK: - AC: mute 「先不用提醒」

    func testMuteSuppressesTerm() {
        LearnedTermStore.markLearned("ziwei.sihua.化忌", defaults: defaults)
        LearnedTermStore.mute("ziwei.sihua.化忌", defaults: defaults)
        let candidate = WenGuResurfaceResolver.resolve(
            todayTermIds: ["ziwei.sihua.化忌"],
            dayKey: "2026-12-10",
            defaults: defaults
        )
        XCTAssertNil(candidate)
    }

    // MARK: - AC: recognition copy only — no guilt / quiz / streak

    func testSoftCopyIsRecognitionOnly() {
        for fragment in [
            WenGuResurface.SoftCopy.chipZh,
            WenGuResurface.SoftCopy.returnZh,
            WenGuResurface.SoftCopy.termsAgainZh,
            WenGuResurface.SoftCopy.recognitionNoteZh,
            WenGuResurface.SoftCopy.muteZh,
        ] {
            XCTAssertFalse(
                WenGuResurface.containsBannedFragment(fragment),
                "banned fragment in: \(fragment)"
            )
        }
        XCTAssertTrue(WenGuResurface.containsBannedFragment("你忘了這個術語"))
        XCTAssertTrue(WenGuResurface.containsBannedFragment("quiz fail streak"))
        XCTAssertTrue(WenGuResurface.bannedFragments.contains("作業"))
        XCTAssertEqual(WenGuResurface.SoftCopy.returnZh, "先回到今日")
        XCTAssertEqual(WenGuResurface.SoftCopy.termsAgainZh, "再看術語")
    }

    func testPlainRefreshWithinSixtyWords() {
        LearnedTermStore.markLearned("ziwei.sihua.化忌", defaults: defaults)
        let candidate = WenGuResurfaceResolver.resolve(
            todayTermIds: ["ziwei.sihua.化忌"],
            dayKey: "2026-12-10",
            defaults: defaults
        )
        XCTAssertNotNil(candidate)
        XCTAssertLessThanOrEqual(
            WenGuResurface.wordCount(candidate!.plainZh),
            WenGuResurface.maxPlainWords
        )
        XCTAssertEqual(WenGuResurface.maxPlainWords, 60)
    }

    // MARK: - AC: todayTermIds from Daily prose (no filler invent)

    func testTodayTermIdsFromGuidanceChips() {
        let guidance = DailyGuidance(
            headline: "化忌入夫妻宮，先看清節奏。",
            body: "今天的化忌提醒你放慢。",
            focus: "命宮主調仍在。",
            doList: ["可選：寫下卡住之處"],
            dontList: ["緩一緩：硬談感情"],
            categories: [],
            invitation: "選一個就好。"
        )
        let ids = WenGuResurfaceResolver.todayTermIds(guidance: guidance)
        XCTAssertTrue(ids.contains("ziwei.sihua.化忌") || ids.contains(where: { $0.contains("化忌") }))
        XCTAssertFalse(ids.isEmpty)
    }

    // MARK: - AC: telemetry names distinct from NS-64 / NS-121

    func testAnalyticsEventNamesDistinctFromLessonAndCuriosity() {
        XCTAssertEqual(AnalyticsEvent.wenguShown.rawValue, "wengu_shown")
        XCTAssertEqual(AnalyticsEvent.wenguOpen.rawValue, "wengu_open")
        XCTAssertEqual(AnalyticsEvent.wenguReturnDaily.rawValue, "wengu_return_daily")
        XCTAssertNotEqual(AnalyticsEvent.wenguShown.rawValue, AnalyticsEvent.dailyLessonOpen.rawValue)
        XCTAssertNotEqual(
            AnalyticsEvent.wenguShown.rawValue,
            AnalyticsEvent.exploreCuriosityShown.rawValue
        )
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.wenguShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.wenguOpen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.wenguReturnDaily))
    }
}
