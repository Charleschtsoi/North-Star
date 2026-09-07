import XCTest
@testable import NorthStar

/// NS-38 — AI star/palace interpretation cards.
final class StarPalaceInterpretationTests: XCTestCase {

    func testDTODecodingSnakeCase() throws {
        let json = """
        {
          "target": "star",
          "text": "紫微落在命宮。",
          "text_zh": "紫微落在命宮。",
          "text_en": "Zi Wei in Life Palace.",
          "cached": false,
          "safety_passed": true,
          "prompt_excerpt": "Star (星曜): 紫微\\nPalace: 命宮"
        }
        """.data(using: .utf8)!
        let dto = try JSONDecoder().decode(InterpretationResponseDTO.self, from: json)
        XCTAssertEqual(dto.target, "star")
        XCTAssertEqual(dto.textZh, "紫微落在命宮。")
        XCTAssertEqual(dto.textEn, "Zi Wei in Life Palace.")
        XCTAssertTrue(dto.safetyPassed)
        XCTAssertFalse(dto.cached)
        XCTAssertTrue(dto.promptExcerpt.contains("紫微"))
    }

    func testRequestEncodingInjectsContextKeys() throws {
        let body = InterpretationRequestBody(
            target: "star",
            starNameZh: "天機",
            palaceNameZh: "遷移",
            palaceBranchZh: "申",
            brightnessZh: "得",
            sihuaKindZh: "化權",
            starsSummary: nil,
            locale: "zh-TW"
        )
        let data = try JSONEncoder().encode(body)
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(obj["star_name_zh"] as? String, "天機")
        XCTAssertEqual(obj["palace_name_zh"] as? String, "遷移")
        XCTAssertEqual(obj["palace_branch_zh"] as? String, "申")
        XCTAssertEqual(obj["brightness_zh"] as? String, "得")
        XCTAssertEqual(obj["sihua_kind_zh"] as? String, "化權")
    }

    func testLocalFallbackIsPhilosophicalNotFearful() {
        let card = InterpretationService.localFallback(
            target: "star",
            starNameZh: "貪狼",
            palaceNameZh: "夫妻",
            palaceBranchZh: "卯",
            brightnessZh: "旺",
            sihuaKindZh: "化忌"
        )
        XCTAssertTrue(card.safetyPassed)
        XCTAssertTrue(card.textZh.contains("貪狼"))
        XCTAssertTrue(card.textZh.contains("夫妻"))
        XCTAssertFalse(card.textZh.contains("死亡"))
        XCTAssertFalse(card.textZh.contains("大凶"))
        XCTAssertTrue(card.textZh.contains("地圖") || card.textZh.contains("節奏"))
        XCTAssertFalse(card.textEn.isEmpty)
    }

    func testPalaceFallbackBilingualReady() {
        let card = InterpretationService.localFallback(
            target: "palace",
            starNameZh: nil,
            palaceNameZh: "財帛",
            palaceBranchZh: "子",
            brightnessZh: nil,
            sihuaKindZh: "化祿"
        )
        XCTAssertEqual(card.target, "palace")
        XCTAssertTrue(card.textZh.contains("財帛"))
        XCTAssertTrue(card.textEn.contains("財帛") || card.textEn.lowercased().contains("map"))
    }
}
