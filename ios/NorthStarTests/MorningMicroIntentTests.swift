import XCTest
@testable import NorthStar

/// NS-112 — Morning 「今日可做」 one-breath micro-intent before 「今日已讀」.
@MainActor
final class MorningMicroIntentTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!
    private var suite: String!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        suite = "northstar.tests.morningMicroIntent.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
        if let suite {
            defaults?.removePersistentDomain(forName: suite)
        }
        defaults = nil
        suite = nil
    }

    // MARK: - Helpers

    private func sampleGuidance(doList: [String], dontList: [String] = []) -> DailyGuidance {
        DailyGuidance(
            headline: "先把一件小事做完再回覆",
            body: "壬水遇流日，留一點空白給自己。",
            focus: "節奏",
            doList: doList,
            dontList: dontList,
            categories: [],
            invitation: "去過你的一天吧。"
        )
    }

    // MARK: - AC: at most one from NS-89 「可選」

    func testPickerTakesFirstChooseItemOnly() {
        let guidance = sampleGuidance(doList: ["先寫下再說", "散步十分鐘"], dontList: ["硬撐會議"])
        let candidate = MorningMicroIntentPicker.resolve(from: guidance)
        XCTAssertNotNil(candidate)
        XCTAssertEqual(candidate?.phraseZh, "先寫下再說")
        XCTAssertTrue(candidate?.displayZh.hasPrefix(MorningMicroIntentCopy.leadZh) == true)
        XCTAssertTrue(candidate?.displayEn.hasPrefix(MorningMicroIntentCopy.leadEn) == true)
    }

    func testPickerNilWhenChooseColumnEmpty() {
        let guidance = sampleGuidance(doList: [], dontList: ["硬撐會議"])
        XCTAssertNil(MorningMicroIntentPicker.resolve(from: guidance))
    }

    // MARK: - AC: agency framing / banned fear FOMO

    func testCopyIsAgencyFramedAndBilingual() {
        XCTAssertEqual(MorningMicroIntentCopy.titleZh, "今日可做")
        XCTAssertEqual(MorningMicroIntentCopy.skipZh, "略過")
        XCTAssertFalse(MorningMicroIntentCopy.titleZh.isEmpty)
        XCTAssertFalse(MorningMicroIntentCopy.titleEn.isEmpty)
        XCTAssertTrue(MorningMicroIntentCopy.leadZh.contains("可選"))
        for banned in ["必須", "大凶", "streak", "你做了嗎"] {
            XCTAssertTrue(MorningMicroIntentPicker.bannedFragments.contains(banned))
        }
    }

    func testSanitizeStripsBannedFragments() {
        let dirty = MorningMicroIntentPicker.sanitize("必須先做 · 大凶")
        XCTAssertFalse(MorningMicroIntentPicker.containsBannedFragment(dirty) && dirty.contains("必須"))
        XCTAssertFalse(dirty.contains("大凶"))
    }

    // MARK: - AC: skip first-class; choose does not block complete

    func testSkipIsFirstClassAndHidesControl() {
        let calendar = Calendar(identifier: .gregorian)
        let day = calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 9))!
        let key = MorningMicroIntentStore.dayKey(for: day, calendar: calendar)
        let candidate = MorningMicroIntentCandidate(
            id: "choose-0",
            phraseZh: "先寫下再說",
            displayZh: "今天可選：先寫下再說",
            displayEn: "Today you might: 先寫下再說"
        )

        XCTAssertTrue(
            MorningMicroIntentStore.shouldPresent(
                ritualComplete: false,
                candidate: candidate,
                dayKey: key,
                defaults: defaults
            )
        )

        XCTAssertTrue(
            MorningMicroIntentStore.markSkipped(on: day, calendar: calendar, defaults: defaults)
        )
        XCTAssertEqual(
            MorningMicroIntentStore.outcome(dayKey: key, defaults: defaults),
            .skipped
        )
        XCTAssertFalse(
            MorningMicroIntentStore.shouldPresent(
                ritualComplete: false,
                candidate: candidate,
                dayKey: key,
                defaults: defaults
            )
        )
    }

    func testChooseIsAcknowledgmentOnlyWithoutOverwritingOnSkip() {
        let calendar = Calendar(identifier: .gregorian)
        let day = calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 9))!
        let key = MorningMicroIntentStore.dayKey(for: day, calendar: calendar)

        XCTAssertTrue(
            MorningMicroIntentStore.markChosen(
                phrase: "先寫下再說",
                on: day,
                calendar: calendar,
                defaults: defaults
            )
        )
        XCTAssertEqual(
            MorningMicroIntentStore.outcome(dayKey: key, defaults: defaults),
            .chosen
        )
        XCTAssertEqual(
            MorningMicroIntentStore.chosenPhrase(dayKey: key, defaults: defaults),
            "先寫下再說"
        )
        // 「今日已讀」 / skip after choose must not erase the acknowledgment.
        XCTAssertFalse(
            MorningMicroIntentStore.markSkipped(on: day, calendar: calendar, defaults: defaults)
        )
        XCTAssertEqual(
            MorningMicroIntentStore.outcome(dayKey: key, defaults: defaults),
            .chosen
        )
    }

    // MARK: - AC: same-day re-open does not re-ask; glance may show line

    func testRitualCompleteHidesMicroIntentAndGlanceShowsChosenLine() {
        let calendar = Calendar(identifier: .gregorian)
        let day = calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 9))!
        let key = MorningMicroIntentStore.dayKey(for: day, calendar: calendar)
        let candidate = MorningMicroIntentCandidate(
            id: "choose-0",
            phraseZh: "先寫下再說",
            displayZh: "今天可選：先寫下再說",
            displayEn: "Today you might: 先寫下再說"
        )

        _ = MorningMicroIntentStore.markChosen(
            phrase: "先寫下再說",
            on: day,
            calendar: calendar,
            defaults: defaults
        )

        XCTAssertFalse(
            MorningMicroIntentStore.shouldPresent(
                ritualComplete: true,
                candidate: candidate,
                dayKey: key,
                defaults: defaults
            )
        )

        let glance = MorningMicroIntentStore.glanceLine(
            dayKey: key,
            language: .zhHant,
            defaults: defaults
        )
        XCTAssertEqual(glance, "今日可做 · 先寫下再說")
    }

    func testDayKeyAlignsWithMorningRitualStore() {
        let calendar = Calendar(identifier: .gregorian)
        let day = calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 9))!
        XCTAssertEqual(
            MorningMicroIntentStore.dayKey(for: day, calendar: calendar),
            MorningRitualStore.dayKey(for: day, calendar: calendar)
        )
    }

    // MARK: - AC: analytics names + helpers

    func testAnalyticsHelpersFireOnce() {
        let dayKey = "2026-11-17"
        AnalyticsService.shared.trackMorningMicroIntentShown(dayKey: dayKey)
        AnalyticsService.shared.trackMorningMicroIntentChosen(dayKey: dayKey)
        AnalyticsService.shared.trackMorningMicroIntentSkipped(dayKey: dayKey, via: "mark_done")

        XCTAssertEqual(memory.count(of: .morningMicroIntentShown), 1)
        XCTAssertEqual(memory.count(of: .morningMicroIntentChosen), 1)
        XCTAssertEqual(memory.count(of: .morningMicroIntentSkipped), 1)
        XCTAssertEqual(
            memory.events.first(where: { $0.event == .morningMicroIntentSkipped })?
                .properties["via"],
            "mark_done"
        )
        // No phrase / PII in analytics properties.
        for event in memory.events {
            XCTAssertNil(event.properties["phrase"])
            XCTAssertNil(event.properties["display"])
        }

        XCTAssertTrue(MorningMicroIntentStore.shouldFireShownAnalytics(dayKey: dayKey, defaults: defaults))
        MorningMicroIntentStore.markShownAnalyticsFired(dayKey: dayKey, defaults: defaults)
        XCTAssertFalse(MorningMicroIntentStore.shouldFireShownAnalytics(dayKey: dayKey, defaults: defaults))

        XCTAssertTrue(MorningMicroIntentStore.shouldFireTerminalAnalytics(dayKey: dayKey, defaults: defaults))
        MorningMicroIntentStore.markTerminalAnalyticsFired(dayKey: dayKey, defaults: defaults)
        XCTAssertFalse(MorningMicroIntentStore.shouldFireTerminalAnalytics(dayKey: dayKey, defaults: defaults))
    }

    // MARK: - AC: no streak / XP / guilt chrome in store copy

    func testNoHabitTrackerChrome() {
        for banned in ["streak", "XP", "你做了嗎", "打卡任務"] {
            XCTAssertTrue(
                MorningMicroIntentPicker.bannedFragments.contains { $0.localizedCaseInsensitiveContains(banned) }
                    || MorningMicroIntentPicker.bannedFragments.contains(banned)
            )
        }
        XCTAssertEqual(MorningMicroIntentStore.shownAnalyticsName, "morning_micro_intent_shown")
        XCTAssertEqual(MorningMicroIntentStore.chosenAnalyticsName, "morning_micro_intent_chosen")
        XCTAssertEqual(MorningMicroIntentStore.skippedAnalyticsName, "morning_micro_intent_skipped")
    }
}
