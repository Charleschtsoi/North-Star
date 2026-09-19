import XCTest
@testable import NorthStar

/// NS-31 — 紫微 大限 timeline UI acceptance coverage.
final class DaxianTimelineTests: XCTestCase {

    // MARK: - Helpers

    private func sampleZiWei(mingBranch: Int = 5, bureau: Int = 3) -> ZiWeiChartPayload {
        // 巳=5 命宮; 木三局 → 起限 3 歲
        let names = SiHuaOverlayEngine.palaceNamesZh
        let palaces: [PalacePayload] = (0..<12).map { domain in
            let branch = (mingBranch - domain + 12) % 12
            return PalacePayload(
                index: domain,
                name: names[domain],
                branch: GanZhi.branchesZh[branch],
                branchIndex: branch,
                isLife: domain == 0,
                isBody: false,
                stars: domain == 0
                    ? [PalaceStar(nameZh: "紫微", className: "major", sihua: nil, brightness: nil)]
                    : []
            )
        }
        return ZiWeiChartPayload(
            mingGongStars: ["紫微"],
            palaces: palaces,
            wuxingJu: WuXingJuPayload(nameZh: "木三局", number: bureau),
            sihua: nil,
            brightness: nil
        )
    }

    // MARK: - Horizontal timeline + current highlighted

    func testTimelineBuildsTwelveDecadesWithCurrentFlag() {
        // 壬=8 yang; male → 順行; 木三局 startAge=3
        let tl = DaxianEngine.timeline(
            mingGongBranchIndex: 5,
            bureauNumber: 3,
            bureauNameZh: "木三局",
            yearStemIndex: 8,
            gender: "male",
            birthYear: 1992,
            referenceAge: 15
        )
        XCTAssertTrue(tl.forward)
        XCTAssertEqual(tl.directionZh, "順行")
        XCTAssertEqual(tl.startAge, 3)
        XCTAssertEqual(tl.decades.count, 12)
        XCTAssertEqual(tl.decades[0].startAge, 3)
        XCTAssertEqual(tl.decades[0].endAge, 12)
        XCTAssertEqual(tl.decades[0].lifeBranchIndex, 5) // natal 命宮
        XCTAssertEqual(tl.decades[1].lifeBranchIndex, 6) // 順 +1
        XCTAssertEqual(tl.decades[1].startAge, 13)
        // Age 15 → second decade (13–22)
        XCTAssertEqual(tl.currentDecade?.index, 1)
        XCTAssertTrue(tl.decades[1].isCurrent)
        XCTAssertFalse(tl.decades[0].isCurrent)
    }

    func testTimelineReverseForYangFemale() {
        let tl = DaxianEngine.timeline(
            mingGongBranchIndex: 5,
            bureauNumber: 4,
            yearStemIndex: 8, // 壬 yang
            gender: "female",
            birthYear: 1990,
            referenceAge: 10
        )
        XCTAssertFalse(tl.forward)
        XCTAssertEqual(tl.directionZh, "逆行")
        XCTAssertEqual(tl.decades[0].lifeBranchIndex, 5)
        XCTAssertEqual(tl.decades[1].lifeBranchIndex, 4) // 逆 −1
    }

    func testCurrentPeriodHighlightedViaIsCurrent() {
        let ziwei = sampleZiWei()
        let tl = DaxianEngine.timeline(
            ziwei: ziwei,
            yearStemZh: "壬",
            gender: "male",
            birthYear: 1992
        )
        let currents = tl.decades.filter(\.isCurrent)
        XCTAssertEqual(currents.count, 1)
        XCTAssertEqual(tl.decadeIndex(containingAge: tl.referenceAge ?? 0), currents.first?.index)
    }

    // MARK: - Tap period → chart updates to that 大限

    func testSelectingDecadeUpdatesOverlayLifePalace() {
        let ziwei = sampleZiWei(mingBranch: 5, bureau: 3)
        let natalBundle = SiHuaOverlayEngine.buildBundle(
            ziwei: ziwei,
            yearStemZh: "壬",
            gender: "male",
            birthYear: 1992,
            selectedDaxianIndex: 0
        )
        let nextBundle = SiHuaOverlayEngine.buildBundle(
            ziwei: ziwei,
            yearStemZh: "壬",
            gender: "male",
            birthYear: 1992,
            selectedDaxianIndex: 1
        )
        let natalLife = natalBundle.payload(for: .daxian)?.palaceNameByBranch[5]
        let nextLifeBranch = (5 + 1) % 12 // 順行 male 壬
        let nextLife = nextBundle.payload(for: .daxian)?.palaceNameByBranch[nextLifeBranch]
        XCTAssertEqual(natalLife, "命宮")
        XCTAssertEqual(nextLife, "命宮")
        // Labels differ between decades.
        XCTAssertNotEqual(
            natalBundle.payload(for: .daxian)?.label,
            nextBundle.payload(for: .daxian)?.label
        )
    }

    func testDisplayPalaceNameChangesWithSelectedDecade() {
        let decade0 = DaxianEngine.Decade(
            index: 0, startAge: 3, endAge: 12, startYear: 1994,
            lifeBranchIndex: 5, stemIndex: 2, isCurrent: false
        )
        let decade1 = DaxianEngine.Decade(
            index: 1, startAge: 13, endAge: 22, startYear: 2004,
            lifeBranchIndex: 6, stemIndex: 3, isCurrent: true
        )
        // Branch 5 is 命宮 under decade0, 父母 under decade1 (逆布 from 6).
        let name0 = DaxianEngine.displayPalaceName(
            natalName: "命宮",
            branchIndex: 5,
            selectedDecade: decade0
        )
        let name1 = DaxianEngine.displayPalaceName(
            natalName: "命宮",
            branchIndex: 5,
            selectedDecade: decade1
        )
        XCTAssertEqual(name0, "命宮") // same as natal
        XCTAssertNotEqual(name0, name1)
        XCTAssertTrue(name1.contains("限"))
        XCTAssertTrue(DaxianEngine.isDaxianLifePalace(branchIndex: 6, selectedDecade: decade1))
        XCTAssertFalse(DaxianEngine.isDaxianLifePalace(branchIndex: 5, selectedDecade: decade1))
    }

    func testOverlayPayloadStemAndTransforms() {
        let decade = DaxianEngine.Decade(
            index: 0, startAge: 3, endAge: 12, startYear: 1994,
            lifeBranchIndex: 5, stemIndex: 8, isCurrent: true // 壬
        )
        let payload = DaxianEngine.overlayPayload(for: decade)
        XCTAssertEqual(payload.layer, .daxian)
        XCTAssertEqual(payload.stemZh, "壬")
        XCTAssertEqual(payload.label, "壬巳")
        XCTAssertEqual(payload.transforms.count, 4)
        XCTAssertTrue(payload.transforms.contains { $0.starNameZh == "天梁" && $0.kindZh == "化祿" })
    }

    // MARK: - AI interpretation hook (Phase 2 stub)

    func testAIInterpretationHookIsPhase2Stub() {
        XCTAssertTrue(DaxianEngine.AIInterpretationHook.isPhase2Stub)
        XCTAssertEqual(
            DaxianEngine.AIInterpretationHook.accessibilityIdentifier,
            "ziwei.daxian.aiHook"
        )
        let decade = DaxianEngine.Decade(
            index: 1, startAge: 13, endAge: 22, startYear: 2004,
            lifeBranchIndex: 6, stemIndex: 3, isCurrent: true
        )
        let prompt = DaxianEngine.AIInterpretationHook.promptStub(for: decade)
        XCTAssertTrue(prompt.contains(decade.labelZh))
        XCTAssertTrue(prompt.contains("Phase 2"))
        XCTAssertFalse(DaxianEngine.AIInterpretationHook.canInvoke(isPremium: false))
        XCTAssertTrue(DaxianEngine.AIInterpretationHook.canInvoke(isPremium: true))
    }

    func testFullTimelinesEntitlementGatesTimeline() {
        XCTAssertFalse(EntitlementDTO.freeFallback.allows("full_timelines"))
        var premium = EntitlementDTO.freeFallback
        premium.isPremium = true
        XCTAssertTrue(premium.allows("full_timelines"))
        XCTAssertEqual(PremiumFeature.fullTimelines.titleZh, "完整大運／流年")
    }
}
