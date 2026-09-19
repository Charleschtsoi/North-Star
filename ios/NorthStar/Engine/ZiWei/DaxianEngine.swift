import Foundation

/// On-device 紫微 大限 timeline for interactive 命盤 (NS-31).
///
/// Mirrors backend `engine/ziwei/transits.py` (NS-19):
/// - Direction: 陽男陰女順行 · 陰男陽女逆行
/// - Start 虛歲 = 五行局 number (水二→2 … 火六→6)
/// - Each decade = 10 years; 大限命宮 steps ±1 palace from natal 命宮
/// - 大限天干 via 五虎遁 from birth-year stem + life-palace branch
enum DaxianEngine {
    /// One 10-year 大限 decade.
    struct Decade: Equatable, Identifiable, Sendable {
        let index: Int
        /// Inclusive 虛歲 start.
        let startAge: Int
        /// Inclusive 虛歲 end.
        let endAge: Int
        /// Approximate civil year when 虛歲 reaches `startAge`.
        let startYear: Int
        /// Earthly-branch cell of 大限命宮 (子=0…亥=11).
        let lifeBranchIndex: Int
        /// 大限天干 index (甲=0…癸=9).
        let stemIndex: Int
        /// True when reference 虛歲 falls in this decade.
        let isCurrent: Bool

        var id: Int { index }

        var lifeBranchZh: String { GanZhi.branchesZh[lifeBranchIndex] }
        var stemZh: String { GanZhi.stemsZh[stemIndex] }
        /// 干支-style label for the decade's 命宮 (e.g. 甲寅).
        var labelZh: String { "\(stemZh)\(lifeBranchZh)" }
        var ageRangeZh: String { "\(startAge)–\(endAge)歲" }
    }

    /// Full 大限 timeline for the natal chart.
    struct Timeline: Equatable, Sendable {
        let forward: Bool
        let startAge: Int
        let bureauNumber: Int
        let bureauNameZh: String?
        let mingGongBranchIndex: Int
        let yearStemIndex: Int
        let gender: String
        let birthYear: Int
        let decades: [Decade]
        let referenceAge: Int?

        var directionZh: String { forward ? "順行" : "逆行" }

        /// Decade containing `ageYears` 虛歲 (or nearest boundary).
        func decadeIndex(containingAge ageYears: Int) -> Int? {
            guard !decades.isEmpty else { return nil }
            if let hit = decades.firstIndex(where: { ageYears >= $0.startAge && ageYears <= $0.endAge }) {
                return hit
            }
            if ageYears < decades[0].startAge { return 0 }
            return decades.count - 1
        }

        func decade(at index: Int) -> Decade? {
            guard decades.indices.contains(index) else { return nil }
            return decades[index]
        }

        var currentDecade: Decade? {
            decades.first(where: \.isCurrent)
        }
    }

    /// Phase 2 AI interpretation hook for a selected 大限 (premium).
    ///
    /// MVP ships the stub only — returns a prompt placeholder; real LLM
    /// wiring lands in Phase 2 (NS-38/NS-40 style interpret endpoint).
    enum AIInterpretationHook {
        static let isPhase2Stub = true

        /// Accessibility / analytics identifier for the stub CTA.
        static let accessibilityIdentifier = "ziwei.daxian.aiHook"

        /// Build a Phase-2-ready prompt stub for the selected decade.
        static func promptStub(for decade: Decade) -> String {
            "解讀\(decade.labelZh)大限（\(decade.ageRangeZh)）— Phase 2"
        }

        /// Whether the hook may be invoked (premium gate). Free users see paywall.
        static func canInvoke(isPremium: Bool) -> Bool {
            isPremium
        }
    }

    // MARK: - Build

    /// Build 大限 decades from natal 命宮 + 五行局 + gender + year stem.
    static func timeline(
        mingGongBranchIndex: Int,
        bureauNumber: Int,
        bureauNameZh: String? = nil,
        yearStemIndex: Int,
        gender: String,
        birthYear: Int,
        decadeCount: Int = 12,
        referenceAge: Int? = nil
    ) -> Timeline {
        let forward = SiHuaOverlayEngine.daxianForward(
            gender: gender,
            yearStemIndex: yearStemIndex
        )
        let startAge = max(2, min(6, bureauNumber))
        let step = forward ? 1 : -1
        let ageRef = referenceAge ?? defaultReferenceAge(birthYear: birthYear)

        var decades: [Decade] = []
        for i in 0..<decadeCount {
            let age0 = startAge + i * 10
            let age1 = age0 + 9
            let lifeBr = (mingGongBranchIndex + step * i + 120) % 12
            let stem = SiHuaOverlayEngine.lifePalaceStemIndex(
                yearStemIndex: yearStemIndex,
                palaceBranchIndex: lifeBr
            )
            decades.append(
                Decade(
                    index: i,
                    startAge: age0,
                    endAge: age1,
                    startYear: birthYear + age0 - 1,
                    lifeBranchIndex: lifeBr,
                    stemIndex: stem,
                    isCurrent: age0 <= ageRef && ageRef <= age1
                )
            )
        }

        return Timeline(
            forward: forward,
            startAge: startAge,
            bureauNumber: startAge,
            bureauNameZh: bureauNameZh,
            mingGongBranchIndex: mingGongBranchIndex,
            yearStemIndex: yearStemIndex,
            gender: gender,
            birthYear: birthYear,
            decades: decades,
            referenceAge: ageRef
        )
    }

    /// Convenience from a `ZiWeiChartPayload` + birth context.
    static func timeline(
        ziwei: ZiWeiChartPayload,
        yearStemZh: String,
        gender: String,
        birthYear: Int,
        decadeCount: Int = 12,
        reference: Date = Date()
    ) -> Timeline {
        let mingBranch = ziwei.palaces.first(where: \.isLife)?.resolvedBranchIndex ?? 2
        let yearStemIndex = GanZhi.stemsZh.firstIndex(of: yearStemZh) ?? 0
        let bureauNumber = ziwei.wuxingJu?.number ?? 3
        let cal = Calendar(identifier: .gregorian)
        let refYear = cal.component(.year, from: reference)
        let age = refYear - birthYear + 1 // 虛歲
        return timeline(
            mingGongBranchIndex: mingBranch,
            bureauNumber: bureauNumber,
            bureauNameZh: ziwei.wuxingJu?.nameZh,
            yearStemIndex: yearStemIndex,
            gender: gender,
            birthYear: birthYear,
            decadeCount: decadeCount,
            referenceAge: age
        )
    }

    /// Layer payload for one selected 大限 — drives chart palace rotation + 四化.
    static func overlayPayload(for decade: Decade) -> SiHuaOverlayEngine.LayerPayload {
        let stemZh = decade.stemZh
        return SiHuaOverlayEngine.LayerPayload(
            layer: .daxian,
            stemZh: stemZh,
            transforms: SiHuaOverlayEngine.transforms(stemZh: stemZh, layer: .daxian),
            palaceNameByBranch: SiHuaOverlayEngine.rotatePalaces(
                lifeBranchIndex: decade.lifeBranchIndex
            ),
            label: decade.labelZh
        )
    }

    /// Display name for a natal palace cell under the selected 大限.
    static func displayPalaceName(
        natalName: String,
        branchIndex: Int,
        selectedDecade: Decade?
    ) -> String {
        guard let decade = selectedDecade else { return natalName }
        let daxianName = SiHuaOverlayEngine.rotatePalaces(
            lifeBranchIndex: decade.lifeBranchIndex
        )[branchIndex] ?? natalName
        if daxianName == natalName { return natalName }
        return "\(natalName) · 限\(SiHuaOverlayEngine.shortPalace(daxianName))"
    }

    /// Whether the cell is the selected 大限命宮.
    static func isDaxianLifePalace(branchIndex: Int, selectedDecade: Decade?) -> Bool {
        selectedDecade?.lifeBranchIndex == branchIndex
    }

    // MARK: - Internals

    static func defaultReferenceAge(birthYear: Int, reference: Date = Date()) -> Int {
        let year = Calendar(identifier: .gregorian).component(.year, from: reference)
        return year - birthYear + 1
    }
}
