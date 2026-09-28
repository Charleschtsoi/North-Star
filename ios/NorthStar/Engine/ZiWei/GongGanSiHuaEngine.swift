import Foundation
import SwiftUI

/// 紫微 宮干四化 advanced overlay (NS-49 / Product Spec §5.3 step 12).
///
/// Each palace carries a heavenly stem via 五虎遁. That stem yields 祿權科忌:
/// - **自化** — palace stem transforms a star sitting in the same palace
/// - **對宮飛入** — opposite palace stem (地支 +6) transforms a star into this palace
///
/// Premium feature key: `gonggan_sihua`.
enum GongGanSiHuaEngine {
    enum TransformType: String, CaseIterable, Sendable, Codable {
        case selfTransform = "self"
        case inward = "inward"

        var titleZh: String {
            switch self {
            case .selfTransform: return "自化"
            case .inward: return "對宮飛入"
            }
        }

        /// Compact glyph for chart badges (自 / 入).
        var compactGlyph: String {
            switch self {
            case .selfTransform: return "自"
            case .inward: return "入"
            }
        }

        var accentColor: Color {
            switch self {
            case .selfTransform:
                return Color.northStarGold
            case .inward:
                return Color(red: 160 / 255, green: 96 / 255, blue: 180 / 255)
            }
        }
    }

    struct Hit: Equatable, Sendable, Identifiable {
        let type: TransformType
        let kindZh: String
        let starNameZh: String
        let sourceStemZh: String
        let sourceBranchIndex: Int
        let palaceBranchIndex: Int

        var id: String {
            "\(type.rawValue)-\(palaceBranchIndex)-\(starNameZh)-\(kindZh)"
        }

        var compactLabel: String {
            "\(type.compactGlyph)\(kindZh.suffix(1))"
        }
    }

    struct PalaceStem: Equatable, Sendable {
        let branchIndex: Int
        let stemZh: String
        let oppositeBranchIndex: Int
        let oppositeStemZh: String
        let transforms: [SiHuaOverlayMark]
        let selfHits: [Hit]
        let inwardHits: [Hit]
    }

    struct Overlay: Equatable, Sendable {
        let yearStemZh: String
        let school: String
        let palaces: [PalaceStem]
        /// starNameZh → hits across all palaces
        let byStar: [String: [Hit]]

        static let empty = Overlay(yearStemZh: "", school: "zhongzhou", palaces: [], byStar: [:])
    }

    // MARK: - Geometry

    static func oppositeBranch(_ branchIndex: Int) -> Int {
        (branchIndex + 6) % 12
    }

    // MARK: - Build

    /// Prefer API ``palace_sihua`` when present; else compute from placed stars.
    static func build(
        ziwei: ZiWeiChartPayload,
        yearStemZh: String,
        school: String = "zhongzhou",
        customTable: [String: [String: String]]? = nil
    ) -> Overlay {
        if let api = ziwei.palaceSihua, !api.palaces.isEmpty {
            return fromAPI(api, yearStemZh: yearStemZh, school: school)
        }
        return compute(
            ziwei: ziwei,
            yearStemZh: yearStemZh,
            school: school,
            customTable: customTable
        )
    }

    static func compute(
        ziwei: ZiWeiChartPayload,
        yearStemZh: String,
        school: String = "zhongzhou",
        customTable: [String: [String: String]]? = nil
    ) -> Overlay {
        let yearStemIndex = GanZhi.stemsZh.firstIndex(of: yearStemZh) ?? 0
        var starsByBranch: [Int: [String]] = [:]
        for palace in ziwei.palaces {
            let br = palace.resolvedBranchIndex
            starsByBranch[br, default: []].append(contentsOf: palace.stars.map(\.nameZh))
        }

        var palaceStems: [PalaceStem] = []
        var byStar: [String: [Hit]] = [:]

        for br in 0..<12 {
            let stemIdx = SiHuaOverlayEngine.lifePalaceStemIndex(
                yearStemIndex: yearStemIndex,
                palaceBranchIndex: br
            )
            let stemZh = GanZhi.stemsZh[stemIdx]
            let opp = oppositeBranch(br)
            let oppStemIdx = SiHuaOverlayEngine.lifePalaceStemIndex(
                yearStemIndex: yearStemIndex,
                palaceBranchIndex: opp
            )
            let oppStemZh = GanZhi.stemsZh[oppStemIdx]

            let ownTransforms = SiHuaOverlayEngine.transforms(
                stemZh: stemZh,
                layer: .natal,
                school: school,
                customTable: customTable
            )
            let oppTransforms = SiHuaOverlayEngine.transforms(
                stemZh: oppStemZh,
                layer: .natal,
                school: school,
                customTable: customTable
            )
            let here = Set(starsByBranch[br] ?? [])

            var selfHits: [Hit] = []
            for mark in ownTransforms where here.contains(mark.starNameZh) {
                let hit = Hit(
                    type: .selfTransform,
                    kindZh: mark.kindZh,
                    starNameZh: mark.starNameZh,
                    sourceStemZh: stemZh,
                    sourceBranchIndex: br,
                    palaceBranchIndex: br
                )
                selfHits.append(hit)
                byStar[mark.starNameZh, default: []].append(hit)
            }

            var inwardHits: [Hit] = []
            for mark in oppTransforms where here.contains(mark.starNameZh) {
                let hit = Hit(
                    type: .inward,
                    kindZh: mark.kindZh,
                    starNameZh: mark.starNameZh,
                    sourceStemZh: oppStemZh,
                    sourceBranchIndex: opp,
                    palaceBranchIndex: br
                )
                inwardHits.append(hit)
                byStar[mark.starNameZh, default: []].append(hit)
            }

            palaceStems.append(
                PalaceStem(
                    branchIndex: br,
                    stemZh: stemZh,
                    oppositeBranchIndex: opp,
                    oppositeStemZh: oppStemZh,
                    transforms: ownTransforms,
                    selfHits: selfHits,
                    inwardHits: inwardHits
                )
            )
        }

        return Overlay(
            yearStemZh: yearStemZh,
            school: school,
            palaces: palaceStems,
            byStar: byStar
        )
    }

    private static func fromAPI(
        _ api: PalaceSiHuaPayload,
        yearStemZh: String,
        school: String
    ) -> Overlay {
        var byStar: [String: [Hit]] = [:]
        var palaceStems: [PalaceStem] = []

        for slot in api.palaces {
            let br = slot.branchIndex
            let selfHits = (slot.selfHits ?? []).compactMap { row -> Hit? in
                guard let kind = row.kindZh, let star = row.starNameZh else { return nil }
                return Hit(
                    type: .selfTransform,
                    kindZh: kind,
                    starNameZh: star,
                    sourceStemZh: row.sourceStemZh ?? slot.stemZh,
                    sourceBranchIndex: row.sourceBranchIndex ?? br,
                    palaceBranchIndex: br
                )
            }
            let inwardHits = (slot.inwardHits ?? []).compactMap { row -> Hit? in
                guard let kind = row.kindZh, let star = row.starNameZh else { return nil }
                return Hit(
                    type: .inward,
                    kindZh: kind,
                    starNameZh: star,
                    sourceStemZh: row.sourceStemZh ?? slot.oppositeStemZh,
                    sourceBranchIndex: row.sourceBranchIndex ?? slot.oppositeBranchIndex,
                    palaceBranchIndex: br
                )
            }
            for hit in selfHits + inwardHits {
                byStar[hit.starNameZh, default: []].append(hit)
            }
            palaceStems.append(
                PalaceStem(
                    branchIndex: br,
                    stemZh: slot.stemZh,
                    oppositeBranchIndex: slot.oppositeBranchIndex,
                    oppositeStemZh: slot.oppositeStemZh,
                    transforms: [],
                    selfHits: selfHits,
                    inwardHits: inwardHits
                )
            )
        }

        return Overlay(
            yearStemZh: api.yearStem ?? yearStemZh,
            school: api.school ?? school,
            palaces: palaceStems,
            byStar: byStar
        )
    }

    // MARK: - Premium

    static let premiumFeature: PremiumFeature = .gongganSiHua

    static func canEnable(isPremium: Bool) -> Bool { isPremium }

    /// Hits for a star when the 宮干 overlay toggle is on.
    static func marks(forStar starNameZh: String, overlay: Overlay, enabled: Bool) -> [Hit] {
        guard enabled else { return [] }
        return overlay.byStar[starNameZh] ?? []
    }
}
