import XCTest
@testable import NorthStar

final class DingpanAssistTests: XCTestCase {
    func testAdjacentShichenWrapsZiHai() {
        let zi = Shichen.all[0]
        let adj = DingpanAssistLogic.adjacentShichen(around: zi)
        XCTAssertEqual(adj.prev.branchZh, "亥")
        XCTAssertEqual(adj.current.branchZh, "子")
        XCTAssertEqual(adj.next.branchZh, "丑")

        let hai = Shichen.all[11]
        let adjHai = DingpanAssistLogic.adjacentShichen(around: hai)
        XCTAssertEqual(adjHai.prev.branchZh, "戌")
        XCTAssertEqual(adjHai.next.branchZh, "子")
    }

    func testOfflineSkeletonShowsCurrentPlusAdjacent() {
        let wu = Shichen.containing(hour: 12)
        let variants = DingpanAssistLogic.offlineSkeletonVariants(
            selected: wu,
            hour: 12,
            minute: 0
        )
        XCTAssertEqual(variants.count, 3)
        XCTAssertEqual(variants.map(\.offset), [-1, 0, 1])
        XCTAssertTrue(variants[1].isCurrent)
        XCTAssertEqual(variants[0].shichen.branchZh, "巳")
        XCTAssertEqual(variants[1].shichen.branchZh, "午")
        XCTAssertEqual(variants[2].shichen.branchZh, "未")
    }

    func testConfirmSelectionReturnsClockFields() {
        let clock = DingpanAssistLogic.confirmedClock(hour: 13, minute: 0)
        XCTAssertEqual(clock.hour, 13)
        XCTAssertEqual(clock.minute, 0)
        XCTAssertEqual(clock.precision, .shichen)

        let exact = DingpanAssistLogic.confirmedClock(hour: 14, minute: 30)
        XCTAssertEqual(exact.hour, 14)
        XCTAssertEqual(exact.minute, 30)
        XCTAssertEqual(exact.precision, .exact)
    }

    func testDingpanResponseDecodesHighlightChanges() throws {
        let json = """
        {
          "version": 1,
          "schema": "dingpan_assist",
          "algorithm": "test",
          "center_shichen_index": 6,
          "center_shichen_branch": "午",
          "variants": [
            {
              "offset": -1,
              "shichen_index": 5,
              "shichen_branch": "巳",
              "hour": 9,
              "minute": 0,
              "ming_gong_branch": "卯",
              "ming_gong_stars": ["天機"],
              "shen_gong_branch": "酉",
              "wuxing_ju": "木三局",
              "day_master": "乙木",
              "identity_summary": "乙木 · 天機",
              "is_current": false,
              "changes": {
                "ming_gong_changed": true,
                "ming_stars_changed": true,
                "ming_stars_added": ["天機"],
                "ming_stars_removed": ["紫微"]
              }
            },
            {
              "offset": 0,
              "shichen_index": 6,
              "shichen_branch": "午",
              "hour": 12,
              "minute": 0,
              "ming_gong_branch": "寅",
              "ming_gong_stars": ["紫微"],
              "shen_gong_branch": "申",
              "wuxing_ju": "土五局",
              "day_master": "乙木",
              "identity_summary": "乙木 · 紫微",
              "is_current": true,
              "changes": {
                "ming_gong_changed": false,
                "ming_stars_changed": false,
                "ming_stars_added": [],
                "ming_stars_removed": []
              }
            },
            {
              "offset": 1,
              "shichen_index": 7,
              "shichen_branch": "未",
              "hour": 13,
              "minute": 0,
              "ming_gong_branch": "丑",
              "ming_gong_stars": ["天府"],
              "shen_gong_branch": "未",
              "wuxing_ju": "金四局",
              "day_master": "乙木",
              "identity_summary": "乙木 · 天府",
              "is_current": false,
              "changes": {
                "ming_gong_changed": true,
                "ming_stars_changed": true,
                "ming_stars_added": ["天府"],
                "ming_stars_removed": ["紫微"]
              }
            }
          ]
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(DingpanAssistResponse.self, from: json)
        XCTAssertEqual(decoded.variants.count, 3)
        XCTAssertTrue(decoded.variants[0].hasHighlight)
        XCTAssertFalse(decoded.variants[1].hasHighlight)
        XCTAssertEqual(decoded.variants[0].mingGongBranch, "卯")
        XCTAssertEqual(decoded.variants[0].changes.mingStarsAdded, ["天機"])
        // Confirm path: adopt neighbor hour/minute
        let chosen = decoded.variants[2]
        let clock = DingpanAssistLogic.confirmedClock(hour: chosen.hour, minute: chosen.minute)
        XCTAssertEqual(clock.hour, 13)
        XCTAssertEqual(Shichen.containing(hour: clock.hour).branchZh, "未")
    }

    func testProfileReaccessEntryPointExists() {
        // Smoke: Profile sheet uses same DingpanAssistLogic + request builder.
        let profile = LocalUserProfile(
            gender: "female",
            birthYear: 1990,
            birthMonth: 5,
            birthDay: 15,
            birthHour: 12,
            birthMinute: 0
        )
        let body = profile.makeGenerateRequest()
        XCTAssertEqual(body.hour, 12)
        let shichen = Shichen.containing(hour: profile.birthHour)
        let variants = DingpanAssistLogic.offlineSkeletonVariants(
            selected: shichen,
            hour: profile.birthHour,
            minute: profile.birthMinute
        )
        XCTAssertEqual(variants.count, 3)
    }
}
