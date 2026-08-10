import XCTest
@testable import NorthStar

final class DualChartDecodingTests: XCTestCase {
    func testDecodesMinimalDualChart() throws {
        let json = """
        {
          "version": 1,
          "schema": "dual_chart",
          "identity": {
            "day_master": "庚金",
            "ming_gong_stars": ["紫微"],
            "summary": "庚金 · 紫微",
            "gender_zh": "女",
            "wuxing_ju": "土五局"
          },
          "bazi": {
            "labels": {"year": "庚午", "month": "辛巳", "day": "庚辰", "hour": "甲申"},
            "day_master": {"stem": "庚", "element_zh": "金", "label_zh": "庚金"},
            "ten_gods": {"day_master": "庚", "by_stem": {"甲": {"stem": "甲", "name_zh": "偏財"}}},
            "element_strength": {
              "five_elements": {"ratios_zh": {"金": 0.5, "木": 0.5}},
              "day_master_strength": {"label_zh": "偏強"}
            },
            "birth": {"lunar": {"label_zh": "一九九〇年四月廿一"}}
          },
          "ziwei": {
            "ming_gong_stars": ["紫微"],
            "palaces": [
              {
                "index": 0,
                "name": "命宮",
                "branch": "戌",
                "is_life": true,
                "is_body": false,
                "stars": [{"name_zh": "紫微", "class": "major", "sihua": null}]
              }
            ],
            "wuxing_ju": {"name_zh": "土五局", "number": 5},
            "sihua": {
              "school_zh": "中州派",
              "transforms": [{"kind_zh": "化祿", "star_name_zh": "廉貞"}]
            }
          }
        }
        """.data(using: .utf8)!

        let chart = try JSONDecoder().decode(DualChartResponse.self, from: json)
        XCTAssertEqual(chart.identity.dayMaster, "庚金")
        XCTAssertEqual(chart.bazi.labels.day, "庚辰")
        XCTAssertEqual(chart.ziwei.palaces.first?.name, "命宮")
        XCTAssertEqual(chart.bazi.elementStrength?.strengthLabelZh, "偏強")
    }
}
