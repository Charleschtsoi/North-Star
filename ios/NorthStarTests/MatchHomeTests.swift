import XCTest
@testable import NorthStar

/// NS-35 — 合盤 add friend + dual compatibility acceptance coverage.
final class MatchHomeTests: XCTestCase {

    func testHepanCategoriesAreTraditionalChinese() {
        XCTAssertEqual(
            HepanCategory.allCases.map(\.rawValue),
            ["愛情", "友情", "事業夥伴"]
        )
    }

    func testMatchTabTitleIsHepan() {
        XCTAssertEqual(AppTab.match.titleZh, "合盤")
    }

    func testFriendshipDTOCodingKeys() throws {
        let json = """
        {
          "username": "north_star",
          "display_name": "北辰",
          "qr_payload": "northstar://friend/abc",
          "is_premium": false
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(ClaimUsernameResponseDTO.self, from: json)
        XCTAssertEqual(decoded.username, "north_star")
        XCTAssertEqual(decoded.qrPayload, "northstar://friend/abc")
        XCTAssertFalse(decoded.isPremium)
    }

    func testCompareDTOIncludesDualScores() throws {
        let json = """
        {
          "overall_score": 70,
          "bazi_score": 68,
          "ziwei_score": 72,
          "category": "友情",
          "category_score": 71,
          "categories": {"愛情": 69, "友情": 71, "事業夥伴": 70},
          "category_labels": ["愛情", "友情", "事業夥伴"],
          "summary_zh": "八字 68 · 紫微 72 — 整體 70"
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(CompatibilityCompareDTO.self, from: json)
        XCTAssertEqual(decoded.baziScore, 68)
        XCTAssertEqual(decoded.ziweiScore, 72)
        XCTAssertEqual(decoded.categories["友情"], 71)
        XCTAssertTrue(decoded.summaryZh.contains("八字"))
        XCTAssertTrue(decoded.summaryZh.contains("紫微"))
    }

    func testSharePermissionsDefaultModel() throws {
        let json = """
        {
          "share_summary": true,
          "share_bazi": false,
          "share_ziwei": false
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(ChartSharePermissionsDTO.self, from: json)
        XCTAssertTrue(decoded.shareSummary)
        XCTAssertFalse(decoded.shareBazi)
        XCTAssertFalse(decoded.shareZiwei)
        XCTAssertFalse(decoded.fullChartOptIn)
    }
}
