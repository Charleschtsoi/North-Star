import XCTest
@testable import NorthStar

/// NS-29 — 紫微 12-palace grid acceptance coverage.
final class ZiWeiPalaceGridTests: XCTestCase {

    private func samplePalaces() -> [PalacePayload] {
        // Full 12 地支 ring so traditional layout can place every cell.
        let names = [
            "命宮", "兄弟", "夫妻", "子女", "財帛", "疾厄",
            "遷移", "交友", "事業", "田宅", "福德", "父母",
        ]
        let branches = ZiWeiGridLayout.branchesZh
        // Rotate so 命宮 sits on 午 for a readable sample.
        let mingBranch = 6 // 午
        return (0..<12).map { i in
            let branchIndex = (mingBranch - i + 12) % 12
            let stars: [PalaceStar]
            if i == 0 {
                stars = [
                    PalaceStar(
                        nameZh: "紫微",
                        className: "major",
                        sihua: nil,
                        brightness: StarBrightnessPayload(level: "miao", levelZh: "廟", rank: 6, tableVersion: 1)
                    ),
                    PalaceStar(
                        nameZh: "天府",
                        className: "major",
                        sihua: nil,
                        brightness: StarBrightnessPayload(level: "wang", levelZh: "旺", rank: 5, tableVersion: 1)
                    ),
                    PalaceStar(nameZh: "左輔", className: "auxiliary", sihua: nil, brightness: nil),
                    PalaceStar(nameZh: "擎羊", className: "malefic", sihua: nil, brightness: nil),
                ]
            } else if i == 1 {
                stars = [
                    PalaceStar(
                        nameZh: "太陽",
                        className: "major",
                        sihua: nil,
                        brightness: StarBrightnessPayload(level: "xian", levelZh: "陷", rank: 0, tableVersion: 1)
                    ),
                ]
            } else {
                stars = []
            }
            return PalacePayload(
                index: i,
                name: names[i],
                branch: branches[branchIndex],
                branchIndex: branchIndex,
                isLife: i == 0,
                isBody: i == 6,
                stars: stars
            )
        }
    }

    private func sampleZiWei() -> ZiWeiChartPayload {
        ZiWeiChartPayload(
            mingGongStars: ["紫微", "天府"],
            palaces: samplePalaces(),
            wuxingJu: WuXingJuPayload(nameZh: "木三局", number: 3),
            sihua: SiHuaPayload(
                schoolZh: "中州派",
                transforms: [SiHuaTransformPayload(kindZh: "化祿", starNameZh: "廉貞")]
            ),
            brightness: nil
        )
    }

    // MARK: - Traditional 4×3 square grid + center info panel

    func testTraditionalBranchCellsFormFourByThreeRing() {
        XCTAssertEqual(ZiWeiGridLayout.gridSize, 4)
        XCTAssertEqual(ZiWeiGridLayout.branchCells.count, 12)
        // Three palaces per side of the square ring.
        let top = ZiWeiGridLayout.branchCells.filter { $0.row == 0 }.count
        let bottom = ZiWeiGridLayout.branchCells.filter { $0.row == 3 }.count
        let left = ZiWeiGridLayout.branchCells.filter { $0.col == 0 }.count
        let right = ZiWeiGridLayout.branchCells.filter { $0.col == 3 }.count
        XCTAssertEqual(top, 4)
        XCTAssertEqual(bottom, 4)
        XCTAssertEqual(left, 4)
        XCTAssertEqual(right, 4)
        // Corner cells shared → unique outer count is 12; center is 2×2.
        XCTAssertTrue(ZiWeiGridLayout.isCenter(row: 1, col: 1))
        XCTAssertTrue(ZiWeiGridLayout.isCenter(row: 2, col: 2))
        XCTAssertFalse(ZiWeiGridLayout.isCenter(row: 0, col: 0))
        // 子 at bottom, 午 at top.
        XCTAssertEqual(ZiWeiGridLayout.cell(forBranchIndex: 0)?.row, 3) // 子
        XCTAssertEqual(ZiWeiGridLayout.cell(forBranchIndex: 6)?.row, 0) // 午
    }

    func testPalaceByBranchMapsAllTwelve() {
        let map = ZiWeiGridLayout.palaceByBranch(samplePalaces())
        XCTAssertEqual(map.count, 12)
        XCTAssertEqual(map[6]?.name, "命宮") // 午
    }

    // MARK: - 14 majors + MVP 輔/煞 catalogs

    func testMajorAndMvpAuxMaleficCatalogs() {
        XCTAssertEqual(StarBrightness.majorStarsZh.count, 14)
        XCTAssertEqual(StarBrightness.auxiliaryStarsZh.count, 6)
        XCTAssertEqual(StarBrightness.maleficStarsZh.count, 6)
        XCTAssertTrue(StarBrightness.majorStarsZh.contains("紫微"))
        XCTAssertTrue(StarBrightness.auxiliaryStarsZh.contains("左輔"))
        XCTAssertTrue(StarBrightness.maleficStarsZh.contains("擎羊"))
        let sample = sampleZiWei().palaces[0].stars.map(\.nameZh)
        XCTAssertTrue(sample.contains("紫微"))
        XCTAssertTrue(sample.contains("左輔"))
        XCTAssertTrue(sample.contains("擎羊"))
    }

    // MARK: - Brightness badges 廟/旺/…/陷

    func testBrightnessLevelsAndLookup() {
        XCTAssertEqual(StarBrightness.levelsZh, ["廟", "旺", "得", "利", "平", "不", "陷"])
        XCTAssertEqual(StarBrightness.lookup(starNameZh: "紫微", branchZh: "午"), "廟")
        XCTAssertEqual(StarBrightness.lookup(starNameZh: "太陽", branchZh: "子"), "陷")
        XCTAssertNil(StarBrightness.lookup(starNameZh: "左輔", branchZh: "子"))
    }

    func testResolvedBrightnessPrefersAPIThenTable() {
        let apiStar = PalaceStar(
            nameZh: "紫微",
            className: "major",
            sihua: nil,
            brightness: StarBrightnessPayload(level: "wang", levelZh: "旺", rank: 5, tableVersion: 1)
        )
        XCTAssertEqual(apiStar.resolvedBrightnessZh(branch: "午"), "旺")

        let fallback = PalaceStar(nameZh: "紫微", className: "major", sihua: nil, brightness: nil)
        XCTAssertEqual(fallback.resolvedBrightnessZh(branch: "午"), "廟")
    }

    // MARK: - 水墨 glow for 廟/旺, muted for 陷

    func testInkWashGlowAndMute() {
        XCTAssertTrue(StarBrightness.isGlowing("廟"))
        XCTAssertTrue(StarBrightness.isGlowing("旺"))
        XCTAssertFalse(StarBrightness.isGlowing("平"))
        XCTAssertTrue(StarBrightness.isMuted("陷"))
        XCTAssertTrue(StarBrightness.isMuted("不"))
        XCTAssertLessThan(StarBrightness.glyphOpacity(for: "陷"), StarBrightness.glyphOpacity(for: "廟"))
    }

    // MARK: - Tap models (star detail / palace analysis)

    func testStarSelectionIdentifiable() {
        let star = sampleZiWei().palaces[0].stars[0]
        let sel = StarSelection(star: star, palaceName: "命宮", palaceBranch: "午", brightnessZh: "廟")
        XCTAssertEqual(sel.id, "紫微-命宮-午")
        XCTAssertEqual(sel.brightnessZh, "廟")
        XCTAssertEqual(sel.palaceName, "命宮")
    }

    func testSanHeAndOpposite() {
        // 午(6) 三合 寅(2)、戌(10); 對宮 子(0)
        XCTAssertEqual(ZiWeiGridLayout.oppositeBranchIndex(6), 0)
        let partners = Set(ZiWeiGridLayout.sanHePartners(of: 6))
        XCTAssertEqual(partners, Set([2, 10]))
    }

    // MARK: - Decoding brightness + branch_index from API

    func testDecodesBrightnessOnPalaceStars() throws {
        let json = """
        {
          "version": 1,
          "schema": "dual_chart",
          "identity": {
            "day_master": "乙木",
            "ming_gong_stars": ["紫微"],
            "summary": "乙木 · 紫微"
          },
          "bazi": {
            "labels": {"year": "壬申", "month": "丁未", "day": "乙未", "hour": "癸未"},
            "day_master": {"stem": "乙", "element_zh": "木", "label_zh": "乙木"}
          },
          "ziwei": {
            "ming_gong_stars": ["紫微"],
            "palaces": [
              {
                "index": 0,
                "name": "命宮",
                "branch": "午",
                "branch_index": 6,
                "is_life": true,
                "is_body": false,
                "stars": [
                  {
                    "name_zh": "紫微",
                    "class": "major",
                    "sihua": null,
                    "brightness": {"level": "miao", "level_zh": "廟", "rank": 6, "table_version": 1}
                  },
                  {"name_zh": "左輔", "class": "auxiliary", "sihua": null, "brightness": null},
                  {"name_zh": "擎羊", "class": "malefic", "sihua": null, "brightness": null}
                ]
              }
            ],
            "wuxing_ju": {"name_zh": "木三局", "number": 3},
            "brightness": {"table_version": 1, "by_star_id": {}}
          }
        }
        """.data(using: .utf8)!
        let chart = try JSONDecoder().decode(DualChartResponse.self, from: json)
        let palace = try XCTUnwrap(chart.ziwei.palaces.first)
        XCTAssertEqual(palace.branchIndex, 6)
        XCTAssertEqual(palace.stars[0].brightness?.levelZh, "廟")
        XCTAssertNil(palace.stars[1].brightness)
        XCTAssertEqual(palace.stars.filter(\.isMajor).count, 1)
        XCTAssertEqual(palace.stars.filter(\.isAuxiliary).count, 1)
        XCTAssertEqual(palace.stars.filter(\.isMalefic).count, 1)
    }
}
