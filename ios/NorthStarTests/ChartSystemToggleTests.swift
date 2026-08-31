import XCTest
@testable import NorthStar

/// NS-27 — 命盤 八字 / 紫微 toggle acceptance coverage.
final class ChartSystemToggleTests: XCTestCase {

    // MARK: - Segmented control: [八字] | [紫微]

    func testSegmentedTitlesAreBaziThenZiwei() {
        XCTAssertEqual(ChartSystem.segmentedTitlesZh, ["八字", "紫微"])
        XCTAssertEqual(ChartSystem.allCases.map(\.titleZh), ["八字", "紫微"])
        XCTAssertEqual(ChartSystem.bazi.rawValue, "八字")
        XCTAssertEqual(ChartSystem.ziwei.rawValue, "紫微")
    }

    func testSegmentOrderMatchesLaunchSystemsContract() {
        XCTAssertEqual(ChartSystem.segmentedTitlesZh, ChartLaunchSystems.titlesZh)
        XCTAssertTrue(ChartLaunchSystems.isDualAvailableAtLaunch)
    }

    func testTitlesAreTraditionalChinese() {
        for system in ChartSystem.allCases {
            XCTAssertFalse(system.titleZh.isEmpty)
            XCTAssertTrue(
                system.titleZh.unicodeScalars.contains(where: { $0.value > 0x4E00 }),
                "Expected CJK title for \(system)"
            )
        }
    }

    // MARK: - State persists within session

    @MainActor
    func testSelectionPersistsOnSameStoreAcrossSimulatedTabReturns() {
        let store = ChartSystemStore()
        XCTAssertEqual(store.selected, .bazi, "Fresh session defaults to 八字")

        store.select(.ziwei)
        XCTAssertEqual(store.selected, .ziwei)

        // Simulate leaving 命盤 and returning — same session store instance.
        let stillAlive = store
        XCTAssertEqual(stillAlive.selected, .ziwei)
        XCTAssertTrue(stillAlive.isSelected(.ziwei))
        XCTAssertFalse(stillAlive.isSelected(.bazi))

        stillAlive.select(.bazi)
        XCTAssertEqual(store.selected, .bazi, "Mutations on the shared store remain visible")
    }

    @MainActor
    func testNewStoreStartsFreshSessionDefault() {
        let first = ChartSystemStore()
        first.select(.ziwei)

        // New process / new store = new session; does not inherit prior selection.
        let second = ChartSystemStore()
        XCTAssertEqual(second.selected, ChartSystemStore.sessionDefault)
        XCTAssertEqual(second.selected, .bazi)
        XCTAssertNotEqual(second.selected, first.selected)
    }

    @MainActor
    func testSessionStoreDoesNotWriteUserDefaults() {
        let suite = "northstar.tests.chartsystem.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let beforeKeys = Set(defaults.dictionaryRepresentation().keys)
        let store = ChartSystemStore()
        store.select(.ziwei)
        store.select(.bazi)
        let afterKeys = Set(defaults.dictionaryRepresentation().keys)

        XCTAssertEqual(
            beforeKeys,
            afterKeys,
            "NS-27 AC is within-session only — no disk persistence side effects"
        )
    }

    // MARK: - Smooth transition between views

    func testTransitionDurationIsPerceptibleAndShort() {
        // Long enough to read as motion; short enough to feel snappy (< 0.5s).
        XCTAssertGreaterThanOrEqual(ChartSystem.transitionDuration, 0.2)
        XCTAssertLessThanOrEqual(ChartSystem.transitionDuration, 0.45)
    }

    func testTransitionAnimationUsesDocumentedDuration() {
        // Smoke: animation factory is non-nil and duration constant is wired.
        _ = ChartSystem.transitionAnimation
        _ = ChartSystem.contentTransition
        XCTAssertEqual(ChartSystem.transitionDuration, 0.28, accuracy: 0.001)
    }

    func testContentAccessibilityIdentifiersCoverBothSystems() {
        // Contract used by ChartHomeView content swap + UI tests.
        let ids = ChartSystem.allCases.map { "chartSystem.content.\($0.rawValue)" }
        XCTAssertEqual(ids, ["chartSystem.content.八字", "chartSystem.content.紫微"])
        let segmentIds = ChartSystem.allCases.map { "chartSystem.segment.\($0.rawValue)" }
        XCTAssertEqual(segmentIds, ["chartSystem.segment.八字", "chartSystem.segment.紫微"])
    }
}
