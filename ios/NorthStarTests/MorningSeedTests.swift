import XCTest
@testable import NorthStar

/// NS-140 — optional 「昨夜所念」 evening→morning anticipation handoff.
final class MorningSeedTests: XCTestCase {

    private var defaults: UserDefaults!
    private var suite: String!

    override func setUp() {
        super.setUp()
        suite = "northstar.tests.morningSeed.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        if let suite {
            defaults?.removePersistentDomain(forName: suite)
        }
        defaults = nil
        suite = nil
        super.tearDown()
    }

    // MARK: - AC: optional seed ≤40 字 / ≤80 EN; default unset

    func testDefaultUnsetAndPlaceholderCopy() {
        XCTAssertNil(MorningSeed.loadPending(defaults: defaults))
        XCTAssertFalse(MorningSeed.hasPending(defaults: defaults))
        XCTAssertEqual(MorningSeed.Copy.placeholderZh, "明天想慢一點開始…")
        XCTAssertEqual(MorningSeed.maxZhLength, 40)
        XCTAssertEqual(MorningSeed.maxEnLength, 80)
    }

    func testZhCappedAtForty() {
        let long = String(repeating: "念", count: 45)
        let stored = MorningSeed.set(
            long,
            forDay: "2026-12-16",
            language: .zhHant,
            defaults: defaults
        )
        XCTAssertEqual(stored?.text.count, 40)
        XCTAssertEqual(MorningSeed.loadPending(defaults: defaults)?.text.count, 40)
    }

    func testEnCappedAtEighty() {
        let long = String(repeating: "a", count: 90)
        let stored = MorningSeed.set(
            long,
            forDay: "2026-12-16",
            language: .en,
            defaults: defaults
        )
        XCTAssertEqual(stored?.text.count, 80)
    }

    func testSetForTomorrowUsesNextDayKey() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = cal.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 21))!
        let pending = MorningSeed.setForTomorrow(
            "慢一點",
            language: .zhHant,
            date: date,
            calendar: cal,
            defaults: defaults
        )
        XCTAssertEqual(pending?.forDay, "2026-12-16")
        XCTAssertEqual(pending?.text, "慢一點")
    }

    // MARK: - AC: morning shows once; no chrome when unset

    func testVisibleOnlyForMatchingUnreadDay() {
        _ = MorningSeed.set("留給明天", forDay: "2026-12-16", defaults: defaults)
        XCTAssertNil(
            MorningSeed.visibleText(
                today: "2026-12-15",
                ritualComplete: false,
                defaults: defaults
            )
        )
        XCTAssertEqual(
            MorningSeed.visibleText(
                today: "2026-12-16",
                ritualComplete: false,
                defaults: defaults
            ),
            "留給明天"
        )
        XCTAssertNil(
            MorningSeed.visibleText(
                today: "2026-12-16",
                ritualComplete: true,
                defaults: defaults
            )
        )
    }

    func testMarkShownClearsPendingOneShot() {
        _ = MorningSeed.set("一次", forDay: "2026-12-16", defaults: defaults)
        MorningSeed.markShown(today: "2026-12-16", defaults: defaults)
        XCTAssertNil(MorningSeed.loadPending(defaults: defaults))
        XCTAssertNil(
            MorningSeed.visibleText(
                today: "2026-12-16",
                ritualComplete: false,
                defaults: defaults
            )
        )
    }

    func testDismissClearsImmediately() {
        _ = MorningSeed.set("點一下", forDay: "2026-12-16", defaults: defaults)
        MorningSeed.dismiss(today: "2026-12-16", defaults: defaults)
        XCTAssertNil(MorningSeed.loadPending(defaults: defaults))
        XCTAssertNil(
            MorningSeed.visibleText(
                today: "2026-12-16",
                ritualComplete: false,
                defaults: defaults
            )
        )
    }

    func testRolloverPurgesStaleSeed() {
        _ = MorningSeed.set("過期", forDay: "2026-12-14", defaults: defaults)
        MorningSeed.purgeIfRolledOver(today: "2026-12-16", defaults: defaults)
        XCTAssertNil(MorningSeed.loadPending(defaults: defaults))
    }

    func testSettingsClearRemovesPending() {
        _ = MorningSeed.set("設定清除", forDay: "2026-12-16", defaults: defaults)
        XCTAssertTrue(MorningSeed.hasPending(defaults: defaults))
        MorningSeed.clear(defaults: defaults)
        XCTAssertFalse(MorningSeed.hasPending(defaults: defaults))
    }

    // MARK: - AC: soft offer after first complete; dismissible

    func testOfferRequiresEverCompletedAndNoPending() {
        XCTAssertFalse(
            MorningSeed.shouldOffer(
                everCompleted: false,
                hasPendingSeed: false,
                offerDismissed: false,
                offerShown: false
            )
        )
        XCTAssertTrue(
            MorningSeed.shouldOffer(
                everCompleted: true,
                hasPendingSeed: false,
                offerDismissed: false,
                offerShown: false
            )
        )
        XCTAssertFalse(
            MorningSeed.shouldOffer(
                everCompleted: true,
                hasPendingSeed: true,
                offerDismissed: false,
                offerShown: false
            )
        )
        MorningSeed.dismissOffer(defaults: defaults)
        XCTAssertFalse(
            MorningSeed.evaluateOffer(ritualCompleteToday: true, defaults: defaults)
        )
    }

    // MARK: - AC: not push / streak / paywall; agency copy

    func testBannedCopyAndAnalyticsNames() {
        for fragment in MorningSeed.bannedCopyFragments {
            XCTAssertFalse(
                MorningSeed.Copy.sheetBodyZh.contains(fragment),
                "banned \(fragment)"
            )
            XCTAssertFalse(
                MorningSeed.Copy.sheetHeadlineZh.contains(fragment),
                "banned \(fragment)"
            )
            XCTAssertFalse(
                MorningSeed.Copy.labelZh.contains(fragment),
                "banned \(fragment)"
            )
        }
        XCTAssertEqual(MorningSeed.AnalyticsName.set, "morning_seed_set")
        XCTAssertEqual(MorningSeed.AnalyticsName.shown, "morning_seed_shown")
        XCTAssertEqual(MorningSeed.AnalyticsName.dismissed, "morning_seed_dismissed")
        XCTAssertEqual(MorningSeed.AnalyticsName.cleared, "morning_seed_cleared")
        XCTAssertEqual(AnalyticsEvent.morningSeedSet.rawValue, "morning_seed_set")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningSeedSet))
    }

    func testAnalyticsPropsLengthBucketOnly() {
        let props = MorningSeed.analyticsProps(
            text: "一二三四五六七八九十",
            surface: "evening"
        )
        XCTAssertEqual(props["surface"], "evening")
        XCTAssertEqual(props["length_bucket"], "1-10")
        XCTAssertNil(props["text"])
        XCTAssertFalse(props.values.contains(where: { $0.contains("一二三") && $0.count > 5 }))
    }

    // MARK: - Wire / source contracts

    func testDailyWiresBannerAndSoftSheet() throws {
        let daily = try String(
            contentsOfFile: Self.sourcePath("Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("MorningSeedBanner"))
        XCTAssertTrue(daily.contains("MorningSeedSheet"))
        XCTAssertTrue(daily.contains("showMorningSeedSheet"))
        XCTAssertTrue(daily.contains("handleEveningMorningSeedSet"))
        XCTAssertTrue(daily.contains("refreshMorningSeed"))
        XCTAssertFalse(daily.contains("你忘了昨夜的約定"))
        XCTAssertFalse(daily.contains("斷了連續"))
    }

    func testEveningCardHasSeedFieldBeforeClose() throws {
        let card = try String(
            contentsOfFile: Self.sourcePath("Views/EveningWindDownCard.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(card.contains("morningSeedField"))
        XCTAssertTrue(card.contains("onMorningSeedSet"))
        XCTAssertTrue(card.contains("closeTonight"))
        // Seed block appears before closeTonight CTA in source order.
        let seedIdx = card.range(of: "eveningWindDown.morningSeedField")!.lowerBound
        let closeIdx = card.range(of: "eveningWindDown.closeTonight")!.lowerBound
        XCTAssertLessThan(seedIdx, closeIdx)
    }

    func testProfileSettingsCanClearSeed() throws {
        let profile = try String(
            contentsOfFile: Self.sourcePath("Views/ProfileView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(profile.contains("MorningSeedEditor"))
        XCTAssertTrue(profile.contains("trackMorningSeedCleared"))
        XCTAssertTrue(profile.contains("晨間儀式") || profile.contains("MorningStackCue.Copy.settingsTitleZh"))
    }

    func testBannerViewExists() throws {
        let banner = try String(
            contentsOfFile: Self.sourcePath("Views/MorningSeedBanner.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(banner.contains("昨夜所念"))
        XCTAssertTrue(banner.contains("morningSeed.banner"))
        XCTAssertFalse(banner.contains("dashed"))
        XCTAssertFalse(banner.contains("SoftPaywall"))
        XCTAssertFalse(banner.contains("UNMutableNotificationContent"))
    }

    private static func sourcePath(_ relative: String) -> String {
        let thisFile = URL(fileURLWithPath: #filePath)
        let iosRoot = thisFile
            .deletingLastPathComponent() // NorthStarTests
            .deletingLastPathComponent() // ios
        return iosRoot
            .appendingPathComponent("NorthStar")
            .appendingPathComponent(relative)
            .path
    }
}
