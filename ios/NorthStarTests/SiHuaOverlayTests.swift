import XCTest
@testable import NorthStar

/// NS-30 — 四化 overlay toggles + 三易合一 acceptance coverage.
final class SiHuaOverlayTests: XCTestCase {

    // MARK: - Toggle colors 本命紅 / 大限綠 / 流年藍 / 流月橘

    func testOverlayLayerTitlesAndColorHints() {
        XCTAssertEqual(SiHuaOverlayLayer.natal.titleZh, "本命")
        XCTAssertEqual(SiHuaOverlayLayer.daxian.titleZh, "大限")
        XCTAssertEqual(SiHuaOverlayLayer.liunian.titleZh, "流年")
        XCTAssertEqual(SiHuaOverlayLayer.liuyue.titleZh, "流月")
        XCTAssertEqual(SiHuaOverlayLayer.natal.colorHintZh, "紅")
        XCTAssertEqual(SiHuaOverlayLayer.daxian.colorHintZh, "綠")
        XCTAssertEqual(SiHuaOverlayLayer.liunian.colorHintZh, "藍")
        XCTAssertEqual(SiHuaOverlayLayer.liuyue.colorHintZh, "橘")
        XCTAssertEqual(SiHuaOverlayLayer.allCases.count, 4)
    }

    // MARK: - Combine overlays

    func testCanCombineMultipleOverlayLayers() {
        var selection = SiHuaOverlaySelection.freeDefault
        XCTAssertEqual(selection.toggle(.daxian, isPremium: true), .changed)
        XCTAssertEqual(selection.toggle(.liunian, isPremium: true), .changed)
        XCTAssertTrue(selection.isOn(.natal))
        XCTAssertTrue(selection.isOn(.daxian))
        XCTAssertTrue(selection.isOn(.liunian))
        XCTAssertFalse(selection.isOn(.liuyue))

        let marks = SiHuaOverlayEngine.marks(
            forStar: "紫微",
            enabled: selection.enabled,
            bundle: sampleBundle()
        )
        // 壬年 紫微化權 (natal) + possible transit — at least natal when enabled.
        XCTAssertTrue(marks.contains { $0.layer == .natal && $0.starNameZh == "紫微" })
    }

    func testCombinedMarksShowDistinctLayerColors() {
        let bundle = sampleBundle()
        let marks = SiHuaOverlayEngine.marks(
            forStar: "天梁",
            enabled: [.natal, .daxian, .liunian, .liuyue],
            bundle: bundle
        )
        // 壬: 天梁化祿 natal — may also appear on other stems; layers must be unique.
        let layers = Set(marks.map(\.layer))
        XCTAssertEqual(layers.count, marks.count)
        XCTAssertTrue(marks.contains { $0.layer == .natal && $0.kindZh == "化祿" })
    }

    // MARK: - Free tier → 本命 only

    func testFreeTierLimitsToNatalOnly() {
        XCTAssertFalse(SiHuaOverlayLayer.natal.requiresPremium)
        XCTAssertTrue(SiHuaOverlayLayer.daxian.requiresPremium)
        XCTAssertTrue(SiHuaOverlayLayer.liunian.requiresPremium)
        XCTAssertTrue(SiHuaOverlayLayer.liuyue.requiresPremium)

        XCTAssertEqual(
            SiHuaOverlayEngine.allowedLayers(isPremium: false),
            [.natal]
        )
        XCTAssertEqual(
            SiHuaOverlayEngine.allowedLayers(isPremium: true),
            Set(SiHuaOverlayLayer.allCases)
        )

        var selection = SiHuaOverlaySelection.freeDefault
        XCTAssertEqual(selection.toggle(.liunian, isPremium: false), .paywall)
        XCTAssertFalse(selection.isOn(.liunian))
        XCTAssertTrue(selection.isOn(.natal))
    }

    func testEntitlementSihuaOverlaysGate() {
        XCTAssertFalse(EntitlementDTO.freeFallback.allows("sihua_overlays"))
        var premium = EntitlementDTO.freeFallback
        premium.isPremium = true
        XCTAssertTrue(premium.allows("sihua_overlays"))
        XCTAssertEqual(PremiumFeature.sihuaOverlays.titleZh, "四化流限疊加")
    }

    // MARK: - 三易合一 when viewing 流年

    func testSanYiHeYiWhenLiunianEnabled() {
        let bundle = sampleBundle()
        let label = SiHuaOverlayEngine.sanYiHeYiLabel(
            branchIndex: 0,
            natalName: "命宮",
            bundle: bundle,
            liunianEnabled: true
        )
        XCTAssertNotNil(label)
        XCTAssertTrue(label!.contains("本命·"))
        XCTAssertTrue(label!.contains("大限·"))
        XCTAssertTrue(label!.contains("流年·"))
        XCTAssertNil(
            SiHuaOverlayEngine.sanYiHeYiLabel(
                branchIndex: 0,
                natalName: "命宮",
                bundle: bundle,
                liunianEnabled: false
            )
        )
    }

    func testRotatePalacesMatchesClassicalNiBu() {
        // 命宮 on 子(0): 命=子, 兄弟=亥, 夫妻=戌 …
        let map = SiHuaOverlayEngine.rotatePalaces(lifeBranchIndex: 0)
        XCTAssertEqual(map[0], "命宮")
        XCTAssertEqual(map[11], "兄弟")
        XCTAssertEqual(map[10], "夫妻")
        XCTAssertEqual(map.count, 12)
    }

    // MARK: - 中州派 table (甲年 example from Product Spec)

    func testZhongzhouJiaYearTransforms() {
        let marks = SiHuaOverlayEngine.transforms(stemZh: "甲", layer: .natal)
        XCTAssertEqual(marks.map(\.starNameZh), ["廉貞", "破軍", "武曲", "太陽"])
        XCTAssertEqual(marks.map(\.kindZh), ["化祿", "化權", "化科", "化忌"])
    }

    func testBuildBundleIncludesAllFourLayers() {
        let ziwei = sampleZiWei(yearStem: "壬")
        let bundle = SiHuaOverlayEngine.buildBundle(
            ziwei: ziwei,
            yearStemZh: "壬",
            gender: "male",
            birthYear: 1992,
            reference: date(2024, 6, 15)
        )
        XCTAssertNotNil(bundle.payload(for: .natal))
        XCTAssertNotNil(bundle.payload(for: .daxian))
        XCTAssertNotNil(bundle.payload(for: .liunian))
        XCTAssertNotNil(bundle.payload(for: .liuyue))
        // 壬年 natal: 天梁祿 紫微權 左輔科 武曲忌
        let natalStars = Set(bundle.payload(for: .natal)!.transforms.map(\.starNameZh))
        XCTAssertEqual(natalStars, ["天梁", "紫微", "左輔", "武曲"])
    }

    func testDaxianDirectionYangMaleForward() {
        XCTAssertTrue(SiHuaOverlayEngine.daxianForward(gender: "male", yearStemIndex: 8)) // 壬
        XCTAssertFalse(SiHuaOverlayEngine.daxianForward(gender: "male", yearStemIndex: 1)) // 乙
    }

    // MARK: - Helpers

    private func sampleBundle() -> SiHuaOverlayEngine.Bundle {
        SiHuaOverlayEngine.buildBundle(
            ziwei: sampleZiWei(yearStem: "壬"),
            yearStemZh: "壬",
            gender: "male",
            birthYear: 1992,
            reference: date(2024, 6, 15)
        )
    }

    private func sampleZiWei(yearStem: String) -> ZiWeiChartPayload {
        let names = SiHuaOverlayEngine.palaceNamesZh
        let branches = GanZhi.branchesZh
        let mingBranch = 0 // 子
        let palaces: [PalacePayload] = (0..<12).map { i in
            let branchIndex = (mingBranch - i + 12) % 12
            let stars: [PalaceStar]
            if i == 0 {
                stars = [
                    PalaceStar(nameZh: "紫微", className: "major", sihua: PalaceStarSiHua(kindZh: "化權"), brightness: nil),
                    PalaceStar(nameZh: "天梁", className: "major", sihua: PalaceStarSiHua(kindZh: "化祿"), brightness: nil),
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
        let transforms = SiHuaOverlayEngine.transforms(stemZh: yearStem, layer: .natal)
        return ZiWeiChartPayload(
            mingGongStars: ["紫微", "天梁"],
            palaces: palaces,
            wuxingJu: WuXingJuPayload(nameZh: "木三局", number: 3),
            sihua: SiHuaPayload(
                schoolZh: "中州派",
                transforms: transforms.map {
                    SiHuaTransformPayload(kindZh: $0.kindZh, starNameZh: $0.starNameZh)
                }
            ),
            brightness: nil
        )
    }

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        var c = DateComponents()
        c.year = y
        c.month = m
        c.day = d
        c.hour = 12
        return Calendar(identifier: .gregorian).date(from: c)!
    }
}
