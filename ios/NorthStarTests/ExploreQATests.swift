import XCTest
@testable import NorthStar

/// NS-44 — Explore conversational AI Q&A.
final class ExploreQATests: XCTestCase {
    func testExploreHomeReplacesPlaceholderInMainTab() throws {
        let mainURL = Bundle.main.bundleURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/MainTabView.swift")
        // Prefer repo-relative path when running from source tree.
        let repoMain = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/MainTabView.swift")
        let source = try String(contentsOf: repoMain, encoding: .utf8)
        XCTAssertTrue(source.contains("ExploreHomeView"))
        XCTAssertFalse(source.contains("PlaceholderTabView(\n                title: AppTab.explore"))
        _ = mainURL
    }

    func testChatViewHasComposerAndPaywall() throws {
        let url = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/ExploreQAChatView.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(source.contains("TextField"))
        XCTAssertTrue(source.contains("SoftPaywallView"))
        XCTAssertTrue(source.contains("deepAI") || source.contains("deep_ai"))
        XCTAssertTrue(source.contains("citations") || source.contains("盤上依據"))
        XCTAssertTrue(source.contains("免費") || source.contains("quota") || source.contains("剩餘"))
    }

    func testChartFactsBuilderCitesDualIdentity() {
        let identity = DualIdentitySummary(
            dayMaster: "壬水",
            mingGongStars: ["紫微", "天府"],
            summary: "壬水 · 紫微天府",
            hasMingGongStars: true,
            birthFingerprint: nil
        )
        let facts = ExploreQAStore.chartFacts(identity: identity)
        XCTAssertEqual(facts.dayMaster, "壬水")
        XCTAssertEqual(facts.mingGongStars, "紫微天府")
        XCTAssertEqual(facts.dualIdentity, "壬水 · 紫微天府")
    }

    func testQuotaExhaustedFlagsPaywall() {
        let exhausted = ExploreQAQuotaDTO(
            isPremium: false,
            limit: 3,
            used: 3,
            remaining: 0,
            resetsOn: "2026-09-23"
        )
        XCTAssertTrue(exhausted.isExhausted)

        let premium = ExploreQAQuotaDTO(
            isPremium: true,
            limit: nil,
            used: 99,
            remaining: nil,
            resetsOn: "2026-09-23"
        )
        XCTAssertFalse(premium.isExhausted)
    }

    func testDTOCodingKeysMatchAPI() throws {
        let json = """
        {
          "answer": "從你的雙盤身份看",
          "answer_zh": "從你的雙盤身份看",
          "answer_en": "From your dual identity",
          "citations": [{"system":"bazi","label":"日主","value":"壬水"}],
          "systems_cited": ["bazi","ziwei"],
          "rag_chunk_ids": ["c1"],
          "safety_passed": true,
          "grounded": true,
          "quota": {
            "is_premium": false,
            "limit": 3,
            "used": 1,
            "remaining": 2,
            "resets_on": "2026-09-23"
          },
          "prompt_excerpt": "## Chart facts",
          "conversation_id": null
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(ExploreQAResponseDTO.self, from: json)
        XCTAssertEqual(decoded.answerZh, "從你的雙盤身份看")
        XCTAssertEqual(decoded.citations.first?.value, "壬水")
        XCTAssertEqual(decoded.quota.remaining, 2)
        XCTAssertTrue(decoded.grounded)
        XCTAssertTrue(decoded.safetyPassed)
    }
}
