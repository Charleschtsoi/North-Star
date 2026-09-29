import XCTest
@testable import NorthStar

/// NS-52 — Phase 3 stub 易經占卜 module.
final class YiJingStubTests: XCTestCase {
    private var repoRoot: URL {
        URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    // MARK: - AC: Placeholder only until Phase 3

    func testModuleIsPhase3StubNotLiveDraw() {
        XCTAssertTrue(YiJingModule.isPhase3Stub)
        XCTAssertEqual(YiJingModule.titleZh, "易經")
        XCTAssertEqual(YiJingModule.moduleNameZh, "易經占卜")

        let stubURL = repoRoot
            .appendingPathComponent("ios/NorthStar/Views/YiJingStubView.swift")
        let source = try! String(contentsOf: stubURL, encoding: .utf8)
        XCTAssertTrue(source.contains("YiJingStubView"))
        XCTAssertTrue(source.contains("Phase 3"))
        XCTAssertTrue(source.contains("不會在此擲幣或產出卦象結果"))
        // No live draw APIs in the stub surface.
        XCTAssertFalse(source.contains("func drawHexagram"))
        XCTAssertFalse(source.contains("CoinToss"))
    }

    func testExploreHostsSecondaryStubEntry() throws {
        let url = repoRoot.appendingPathComponent("ios/NorthStar/Views/ExploreHomeView.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(source.contains("yiJingStubCard"))
        XCTAssertTrue(source.contains("YiJingStubView"))
        XCTAssertTrue(source.contains(YiJingModule.exploreCTAAccessibilityId))
        XCTAssertTrue(source.contains("Phase 3"))
        // Keep first-viewport composition: ask + academy still present.
        XCTAssertTrue(source.contains("askCard"))
        XCTAssertTrue(source.contains("academyCard"))
    }

    // MARK: - AC: Hexagram draw + interpretation outline documented

    func testOutlineDocumentExistsWithDrawAndInterpretation() throws {
        let url = repoRoot.appendingPathComponent(YiJingModule.outlineDocPath)
        let text = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(text.contains("起卦") || text.contains("Hexagram draw"))
        XCTAssertTrue(text.contains("三枚銅錢") || text.contains("three-coin"))
        XCTAssertTrue(text.contains("本卦"))
        XCTAssertTrue(text.contains("之卦") || text.contains("transformed"))
        XCTAssertTrue(text.contains("解卦") || text.contains("Interpretation"))
        XCTAssertTrue(text.contains("動爻") || text.contains("changing"))
        XCTAssertTrue(text.contains("NS-52"))
        XCTAssertTrue(text.contains("Phase 3"))
    }

    // MARK: - AC: Not in MVP critical path

    func testNotOnMvpCriticalPath() throws {
        XCTAssertFalse(YiJingModule.isMvpCriticalPath)

        let tabs = AppTab.orderedTitlesZh
        XCTAssertEqual(tabs, ["命盤", "每日", "合盤", "探索", "我的"])
        XCTAssertFalse(tabs.contains("易經"))

        let mainURL = repoRoot.appendingPathComponent("ios/NorthStar/Views/MainTabView.swift")
        let main = try String(contentsOf: mainURL, encoding: .utf8)
        // Shell must not require YiJing for tab content.
        XCTAssertTrue(main.contains("ExploreHomeView"))
        XCTAssertFalse(main.contains("YiJingStubView()"))
    }
}
