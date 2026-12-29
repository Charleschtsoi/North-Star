import XCTest
@testable import NorthStar

/// NS-154 — Stage-A-sufficient 「今天先到這」 early close.
final class MorningEarlyCloseTests: XCTestCase {

    private var defaults: UserDefaults!
    private var suite: String!

    override func setUp() {
        super.setUp()
        suite = "northstar.tests.morningEarlyClose.\(UUID().uuidString)"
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

    // MARK: - AC: offer gate

    func testOffersEarlyCloseOnlyOnLockedStageA() {
        XCTAssertTrue(
            MorningEarlyClose.shouldOfferEarlyClose(
                stagingActive: true,
                stageBExpanded: false,
                ritualComplete: false
            )
        )
        XCTAssertFalse(
            MorningEarlyClose.shouldOfferEarlyClose(
                stagingActive: true,
                stageBExpanded: true,
                ritualComplete: false
            )
        )
        XCTAssertFalse(
            MorningEarlyClose.shouldOfferEarlyClose(
                stagingActive: false,
                stageBExpanded: false,
                ritualComplete: false
            )
        )
        XCTAssertFalse(
            MorningEarlyClose.shouldOfferEarlyClose(
                stagingActive: true,
                stageBExpanded: false,
                ritualComplete: true
            )
        )
    }

    // MARK: - AC: same day-key as NS-78

    func testEarlyCloseUsesSameCompleteDayKeyAsNS78() {
        let day = "2026-12-29"
        let calendar = Calendar(identifier: .gregorian)
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 29
        comps.hour = 8
        let date = calendar.date(from: comps)!

        let condition = MorningRitualCompleteCondition(
            identityVisible: true,
            primaryInsightSeen: true,
            usedCheckIn: false,
            usedExplicitDone: true
        )
        XCTAssertTrue(
            MorningRitualStore.markComplete(
                condition: condition,
                on: date,
                calendar: calendar,
                defaults: defaults
            )
        )
        MorningEarlyClose.markEarlyClose(dayKey: day, defaults: defaults)

        XCTAssertTrue(MorningRitualStore.isComplete(dayKey: day, defaults: defaults))
        XCTAssertTrue(MorningEarlyClose.didEarlyClose(dayKey: day, defaults: defaults))
        // Same store prefix as NS-78 — no second complete flag invented.
        XCTAssertEqual(MorningRitualStore.dayKey(for: date, calendar: calendar), day)
    }

    // MARK: - AC: then-expand once; complete stays

    func testThenExpandFiresOnceAndCompleteStays() {
        let day = "2026-12-29"
        MorningEarlyClose.markEarlyClose(dayKey: day, defaults: defaults)
        XCTAssertTrue(MorningEarlyClose.shouldFireThenExpand(dayKey: day, defaults: defaults))
        MorningEarlyClose.markThenExpandFired(dayKey: day, defaults: defaults)
        XCTAssertFalse(MorningEarlyClose.shouldFireThenExpand(dayKey: day, defaults: defaults))

        // Without early close, then-expand never fires.
        let other = "2026-12-30"
        XCTAssertFalse(MorningEarlyClose.shouldFireThenExpand(dayKey: other, defaults: defaults))
    }

    // MARK: - AC: agency copy

    func testCopyIsAgencyAndBansGuilt() {
        XCTAssertEqual(MorningEarlyClose.Copy.earlyCloseZh, "今天先到這")
        XCTAssertFalse(MorningEarlyClose.containsBannedCopy(MorningEarlyClose.Copy.earlyCloseZh))
        XCTAssertFalse(MorningEarlyClose.containsBannedCopy(MorningEarlyClose.Copy.softHintZh))
        XCTAssertFalse(MorningEarlyClose.containsBannedCopy(MorningRitualCompleteCopy.doneZh))

        XCTAssertTrue(MorningEarlyClose.containsBannedCopy("你還沒看完"))
        XCTAssertTrue(MorningEarlyClose.containsBannedCopy("斷了連續"))
        XCTAssertTrue(MorningEarlyClose.containsBannedCopy("運勢未解鎖"))
        XCTAssertTrue(MorningEarlyClose.containsBannedCopy("streak unlock"))
    }

    func testCoordinatorSurfacesEarlyCloseCTA() {
        XCTAssertEqual(MorningRevealCoordinator.Copy.earlyCloseZh, "今天先到這")
        XCTAssertEqual(
            MorningRevealCoordinator.Copy.earlyCloseCTA(language: .zhHant),
            "今天先到這"
        )
        XCTAssertEqual(
            MorningRevealCoordinator.Copy.earlyCloseCTA(language: .en),
            "That's enough for today"
        )
    }

    // MARK: - AC: analytics event names

    func testAnalyticsEventNames() {
        XCTAssertEqual(MorningEarlyClose.earlyCloseEvent, "morning_early_close")
        XCTAssertEqual(MorningEarlyClose.thenExpandEvent, "morning_early_close_then_expand")
        XCTAssertEqual(AnalyticsEvent.morningEarlyClose.rawValue, "morning_early_close")
        XCTAssertEqual(
            AnalyticsEvent.morningEarlyCloseThenExpand.rawValue,
            "morning_early_close_then_expand"
        )
        XCTAssertEqual(AnalyticsEvent.morningEarlyClose.titleZh, "今天先到這")
        XCTAssertEqual(AnalyticsEvent.morningEarlyCloseThenExpand.titleZh, "先到這後展開")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningEarlyClose))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningEarlyCloseThenExpand))
    }
}
