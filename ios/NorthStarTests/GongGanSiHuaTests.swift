import XCTest
@testable import NorthStar

/// NS-49 — 宮干四化 self + inward overlay + premium gate.
final class GongGanSiHuaTests: XCTestCase {
    func testOppositeBranchIsPlusSix() {
        XCTAssertEqual(GongGanSiHuaEngine.oppositeBranch(0), 6)
        XCTAssertEqual(GongGanSiHuaEngine.oppositeBranch(2), 8)
        XCTAssertEqual(GongGanSiHuaEngine.oppositeBranch(8), 2)
        XCTAssertEqual(GongGanSiHuaEngine.oppositeBranch(11), 5)
    }

    func testComputesTwelvePalaceStems() {
        let overlay = GongGanSiHuaEngine.compute(
            ziwei: sampleChart(starsAtYin: ["天同"]),
            yearStemZh: "甲"
        )
        XCTAssertEqual(overlay.palaces.count, 12)
        // 甲年寅宮干 = 丙
        let yin = overlay.palaces.first { $0.branchIndex == 2 }
        XCTAssertEqual(yin?.stemZh, "丙")
        XCTAssertEqual(yin?.oppositeBranchIndex, 8)
        XCTAssertEqual(yin?.oppositeStemZh, "壬")
    }

    func testSelfTransformation() {
        // 丙干 → 天同化祿; place 天同 on 寅 → 自化
        let overlay = GongGanSiHuaEngine.compute(
            ziwei: sampleChart(starsAtYin: ["天同"]),
            yearStemZh: "甲"
        )
        let yin = overlay.palaces.first { $0.branchIndex == 2 }!
        XCTAssertTrue(yin.selfHits.contains { $0.starNameZh == "天同" && $0.type == .selfTransform })
        XCTAssertEqual(yin.selfHits.first?.type.titleZh, "自化")
    }

    func testInwardFromOppositePalace() {
        // 壬干 at 申 → 天梁化祿; place 天梁 on 寅 → 對宮飛入
        let overlay = GongGanSiHuaEngine.compute(
            ziwei: sampleChart(starsAtYin: ["天梁"]),
            yearStemZh: "甲"
        )
        let yin = overlay.palaces.first { $0.branchIndex == 2 }!
        XCTAssertTrue(yin.selfHits.isEmpty)
        XCTAssertEqual(yin.inwardHits.count, 1)
        XCTAssertEqual(yin.inwardHits[0].starNameZh, "天梁")
        XCTAssertEqual(yin.inwardHits[0].type, .inward)
        XCTAssertEqual(yin.inwardHits[0].type.titleZh, "對宮飛入")
        XCTAssertEqual(yin.inwardHits[0].sourceStemZh, "壬")
    }

    func testPremiumGate() {
        XCTAssertEqual(GongGanSiHuaEngine.premiumFeature, .gongganSiHua)
        XCTAssertEqual(PremiumFeature.gongganSiHua.rawValue, "gonggan_sihua")
        XCTAssertEqual(PremiumFeature.gongganSiHua.titleZh, "宮干四化")
        XCTAssertFalse(GongGanSiHuaEngine.canEnable(isPremium: false))
        XCTAssertTrue(GongGanSiHuaEngine.canEnable(isPremium: true))
        XCTAssertTrue(EntitlementDTO.freeFallback.premiumFeatures.contains("gonggan_sihua"))
    }

    func testMarksHiddenWhenToggleOff() {
        let overlay = GongGanSiHuaEngine.compute(
            ziwei: sampleChart(starsAtYin: ["天同"]),
            yearStemZh: "甲"
        )
        XCTAssertTrue(
            GongGanSiHuaEngine.marks(forStar: "天同", overlay: overlay, enabled: false).isEmpty
        )
        XCTAssertFalse(
            GongGanSiHuaEngine.marks(forStar: "天同", overlay: overlay, enabled: true).isEmpty
        )
    }

    // MARK: - Fixtures

    private func sampleChart(starsAtYin: [String]) -> ZiWeiChartPayload {
        let names = SiHuaOverlayEngine.palaceNamesZh
        var palaces: [PalacePayload] = []
        for (i, name) in names.enumerated() {
            // Put 命宮 on 寅 (branch 2) for a familiar layout; domain index = offset from 命.
            let branch = (2 - i + 12) % 12
            let stars: [PalaceStar]
            if branch == 2 {
                stars = starsAtYin.map {
                    PalaceStar(nameZh: $0, className: "major", sihua: nil, brightness: nil)
                }
            } else {
                stars = []
            }
            palaces.append(
                PalacePayload(
                    index: i,
                    name: name,
                    branch: GanZhi.branchesZh[branch],
                    branchIndex: branch,
                    isLife: i == 0,
                    isBody: false,
                    stars: stars
                )
            )
        }
        return ZiWeiChartPayload(
            mingGongStars: starsAtYin,
            palaces: palaces,
            wuxingJu: WuXingJuPayload(nameZh: "水二局", number: 2),
            sihua: nil,
            brightness: nil,
            palaceSihua: nil
        )
    }
}
