import XCTest
@testable import NorthStar

/// NS-149 — Explore 「這一頁夠了」 finite micro-lesson close.
@MainActor
final class ExploreSessionCloseTests: XCTestCase {
    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    // MARK: - Soft copy

    func testPrimaryCloseCopyIsAgencyCalm() {
        XCTAssertEqual(ExploreSessionClose.SoftCopy.enoughZh, "這一頁夠了")
        XCTAssertEqual(ExploreSessionClose.SoftCopy.enoughEn, "This page is enough")
        XCTAssertEqual(ExploreSessionClose.SoftCopy.enoughAltZh, "先這樣就好")
        XCTAssertEqual(ExploreSessionClose.SoftCopy.curiosityZh, "下一個好奇")
        XCTAssertTrue(ExploreSessionClose.primaryCopyIsSafe)
        XCTAssertTrue(ExploreSessionClose.isCopySafe(ExploreSessionClose.SoftCopy.enoughZh))
        XCTAssertFalse(ExploreSessionClose.isCopySafe("別放棄"))
        XCTAssertFalse(ExploreSessionClose.isCopySafe("今日未完成"))
        XCTAssertFalse(ExploreSessionClose.isCopySafe("only 2 left today"))
        XCTAssertFalse(ExploreSessionClose.isCopySafe("earn XP now"))
        XCTAssertFalse(ExploreSessionClose.isCopySafe("keep your streak"))
    }

    func testEntryContextsCoverReturnSurfaces() {
        let raw = ExploreSessionClose.EntryContext.allCases.map(\.rawValue)
        XCTAssertEqual(Set(raw), Set(["daily", "explore", "chart", "lesson"]))
    }

    func testSurfacesCoverMicroExplainHosts() {
        let raw = ExploreSessionClose.Surface.allCases.map(\.rawValue)
        XCTAssertTrue(raw.contains("glossary"))
        XCTAssertTrue(raw.contains("daily_term"))
        XCTAssertTrue(raw.contains("bridge"))
        XCTAssertTrue(raw.contains("lesson"))
        XCTAssertTrue(raw.contains("locate"))
    }

    func testElapsedSecondsNeverNegative() {
        let opened = Date().addingTimeInterval(-12.4)
        let elapsed = ExploreSessionClose.elapsedSeconds(since: opened)
        XCTAssertGreaterThanOrEqual(elapsed, 12)
        let future = Date().addingTimeInterval(30)
        XCTAssertEqual(ExploreSessionClose.elapsedSeconds(since: future), 0)
    }

    // MARK: - Shared footer wiring (source contracts)

    func testFooterAndHostsExposeEnoughCTA() throws {
        let footer = try Self.readSource("Views/ExploreSessionFooter.swift")
        XCTAssertTrue(footer.contains("struct ExploreSessionFooter"))
        XCTAssertTrue(footer.contains("exploreSession.enoughCTA") || footer.contains("enoughAccessibilityId"))
        XCTAssertTrue(footer.contains("ExploreSessionClose.SoftCopy.enough"))
        XCTAssertTrue(footer.contains("NorthStarPrimaryButtonStyle"))
        // Secondary curiosity is text-link only — no unread / XP chrome.
        XCTAssertFalse(footer.lowercased().contains("badge"))
        XCTAssertFalse(footer.contains("XP"))
        XCTAssertFalse(footer.lowercased().contains("streak"))

        let daily = try Self.readSource("Views/DailyTermExplainSheet.swift")
        XCTAssertTrue(daily.contains("ExploreSessionFooter"))
        XCTAssertTrue(daily.contains("trackExplorePageClose"))
        XCTAssertTrue(daily.contains("EntryContext.daily"))

        let glossary = try Self.readSource("Views/GlossaryAcademyView.swift")
        XCTAssertTrue(glossary.contains("ExploreSessionFooter"))
        XCTAssertTrue(glossary.contains("explore.glossary.enoughCTA"))
        XCTAssertTrue(glossary.contains("trackExplorePageClose"))

        let bridge = try Self.readSource("Views/DualThemeBridgeView.swift")
        XCTAssertTrue(bridge.contains("ExploreSessionFooter"))
        XCTAssertTrue(bridge.contains("exploreBridge.closeCTA"))
        XCTAssertTrue(bridge.contains("trackExplorePageClose"))

        let lesson = try Self.readSource("Views/ExploreLessonView.swift")
        XCTAssertTrue(lesson.contains("ExploreSessionFooter"))
        XCTAssertTrue(lesson.contains("exploreLesson.enoughCTA"))
        XCTAssertTrue(lesson.contains("handlePageEnough"))
        XCTAssertTrue(lesson.contains("persistIfNeeded"))
        // Path graduation remains distinct from page close.
        XCTAssertTrue(lesson.contains("exploreLesson.doneCTA"))
        XCTAssertTrue(lesson.contains("學完了") || lesson.contains("doneCTA"))
    }

    func testDailyTermDismissUsesSharedEnoughCopy() {
        XCTAssertEqual(
            DailyTermChipL10n.string(DailyTermChipKeys.dismiss, language: .zhHant),
            ExploreSessionClose.SoftCopy.enoughZh
        )
        XCTAssertEqual(
            DailyTermChipL10n.string(DailyTermChipKeys.dismiss, language: .en),
            ExploreSessionClose.SoftCopy.enoughEn
        )
        XCTAssertEqual(DualThemeBridge.SoftCopy.closeZh, ExploreSessionClose.SoftCopy.enoughZh)
    }

    func testNoAutoOpenNextInCloseHandlers() throws {
        let lesson = try Self.readSource("Views/ExploreLessonView.swift")
        // Close path must persist then dismiss — never call openModule / next lesson push.
        XCTAssertTrue(lesson.contains("handlePageEnough"))
        let handleRegion = lesson.components(separatedBy: "private func handlePageEnough()").last ?? ""
        let firstChunk = String(handleRegion.prefix(500))
        XCTAssertTrue(firstChunk.contains("persistIfNeeded"))
        XCTAssertTrue(firstChunk.contains("dismiss()"))
        XCTAssertFalse(firstChunk.contains("openModule"))
        XCTAssertFalse(firstChunk.contains("NavigationLink"))
    }

    // MARK: - Analytics

    func testPageCloseAnalyticsOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.explorePageClose.rawValue, "explore_page_close")
        XCTAssertEqual(AnalyticsEvent.explorePageNudgeAccept.rawValue, "explore_page_nudge_accept")
        XCTAssertEqual(AnalyticsEvent.explorePageClose.titleZh, "這一頁夠了")
        XCTAssertEqual(AnalyticsEvent.explorePageNudgeAccept.titleZh, "接下一個好奇")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.explorePageClose))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.explorePageNudgeAccept))

        AnalyticsService.shared.trackExplorePageClose(
            surface: "daily_term",
            entryContext: "daily",
            secondsOpen: 8,
            glossaryKey: "bazi.day_master"
        )
        AnalyticsService.shared.trackExplorePageNudgeAccept(
            surface: "bridge",
            nextId: "wealth"
        )

        let names = memory.events.map(\.name)
        XCTAssertTrue(names.contains("explore_page_close"))
        XCTAssertTrue(names.contains("explore_page_nudge_accept"))

        let close = memory.events.first { $0.name == "explore_page_close" }
        XCTAssertEqual(close?.properties["surface"], "daily_term")
        XCTAssertEqual(close?.properties["entry_context"], "daily")
        XCTAssertEqual(close?.properties["seconds_open"], "8")
        XCTAssertEqual(close?.properties["glossary_key"], "bazi.day_master")

        let nudge = memory.events.first { $0.name == "explore_page_nudge_accept" }
        XCTAssertEqual(nudge?.properties["surface"], "bridge")
        XCTAssertEqual(nudge?.properties["next_id"], "wealth")
    }

    // MARK: - Helpers

    private static func readSource(_ relative: String) throws -> String {
        let candidates = [
            "ios/NorthStar/\(relative)",
            "NorthStar/\(relative)",
            "../NorthStar/\(relative)",
        ]
        for path in candidates {
            if let data = FileManager.default.contents(atPath: path),
               let text = String(data: data, encoding: .utf8)
            {
                return text
            }
        }
        // Resolve from test bundle → repo root heuristic.
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // NorthStarTests
            .deletingLastPathComponent() // ios
            .appendingPathComponent("NorthStar")
            .appendingPathComponent(relative)
        return try String(contentsOf: url, encoding: .utf8)
    }
}
