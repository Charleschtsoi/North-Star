import Combine
import Foundation

/// Onboarding dual-chart reveal phases (NS-24 / Product Spec §3.1).
///
/// Flow: loading → 八字四柱 card-flip → 紫微十二宮 build → 五行+命宮 summary.
/// Reduced-motion skips staged animation and lands on summary immediately.
enum DualChartRevealPhase: Equatable, Sendable {
    case idle
    case loading
    case error(message: String)
    /// `visibleCount` is how many of the four 年/月/日/時 pillars have flipped (0…4).
    case baziFlip(visibleCount: Int)
    /// `visibleCount` is how many of the twelve 宮 have built in (0…12).
    case ziweiBuild(visibleCount: Int)
    case summary
}

/// Snapshot consumed by `DualChartRevealView` — built from dual chart and/or offline natal.
struct DualChartRevealContent: Equatable, Sendable {
    struct Pillar: Equatable, Sendable, Identifiable {
        var id: String { title }
        let title: String
        let label: String
    }

    let pillars: [Pillar]
    /// 五行 ratios keyed by 木/火/土/金/水 (0…1).
    let fiveElementRatios: [String: Double]
    let dayMaster: String
    let mingGongStars: [String]
    let identitySummary: String
    let palaces: [PalacePayload]
    let wuxingJuZh: String?
    /// `true` when 紫微 palaces came from a dual-chart response.
    let hasZiWei: Bool

    /// Ordered 宮 for radial build — start at 命宮, then clockwise on 地支 ring.
    var radialPalaceOrder: [PalacePayload] {
        DualChartRevealTiming.radialBuildOrder(palaces: palaces)
    }

    /// - Parameter precision: NS-108 — when ``unknown``, suppress confident 命宮主星 claims.
    static func from(
        chart: DualChartResponse?,
        natal: NatalBaZi?,
        precision: BirthTimePrecisionKind = .shichen
    ) -> DualChartRevealContent? {
        let unknownTime = BirthTimeHonestyPolicy.requiresHonesty(precision)
        if let chart {
            let pillars = [
                Pillar(title: "年", label: chart.bazi.labels.year),
                Pillar(title: "月", label: chart.bazi.labels.month),
                Pillar(title: "日", label: chart.bazi.labels.day),
                Pillar(title: "時", label: unknownTime
                    ? BirthTimeHonestyPolicy.unknownTimeLabelZh
                    : chart.bazi.labels.hour),
            ]
            let ratios = chart.bazi.elementStrength?.fiveElements?.ratiosZh
                ?? (natal.map { ChartPatternEngine.snapshot(for: $0).strength.fiveElements.ratios } ?? [:])
            let dayMaster = chart.identity.dayMaster.isEmpty
                ? (natal?.dayMasterLabelZh ?? chart.bazi.dayMaster.labelZh)
                : chart.identity.dayMaster
            let stars = unknownTime
                ? []
                : (chart.identity.mingGongStars.isEmpty
                    ? chart.ziwei.mingGongStars
                    : chart.identity.mingGongStars)
            let summary = unknownTime
                ? BirthTimeHonestyCopy.climaxIdentityZh(dayMaster: dayMaster)
                : (chart.identity.summary.isEmpty
                    ? DualIdentitySummary.format(dayMaster: dayMaster, mingGongStars: stars)
                    : chart.identity.summary)
            return DualChartRevealContent(
                pillars: pillars,
                fiveElementRatios: ratios,
                dayMaster: dayMaster,
                mingGongStars: stars,
                identitySummary: summary,
                palaces: unknownTime ? [] : chart.ziwei.palaces,
                wuxingJuZh: unknownTime ? nil : (chart.ziwei.wuxingJu?.nameZh ?? chart.identity.wuxingJu),
                hasZiWei: unknownTime ? false : !chart.ziwei.palaces.isEmpty
            )
        }
        guard let natal else { return nil }
        let ratios = ChartPatternEngine.snapshot(for: natal).strength.fiveElements.ratios
        return DualChartRevealContent(
            pillars: [
                Pillar(title: "年", label: natal.yearLabel),
                Pillar(title: "月", label: natal.monthLabel),
                Pillar(title: "日", label: natal.dayLabel),
                Pillar(title: "時", label: unknownTime
                    ? BirthTimeHonestyPolicy.unknownTimeLabelZh
                    : natal.hourLabel),
            ],
            fiveElementRatios: ratios,
            dayMaster: natal.dayMasterLabelZh,
            mingGongStars: [],
            identitySummary: unknownTime
                ? BirthTimeHonestyCopy.climaxIdentityZh(dayMaster: natal.dayMasterLabelZh)
                : DualIdentitySummary.format(
                    dayMaster: natal.dayMasterLabelZh,
                    mingGongStars: []
                ),
            palaces: [],
            wuxingJuZh: nil,
            hasZiWei: false
        )
    }
}

/// Timing + build-order helpers for the reveal animation (testable without SwiftUI).
enum DualChartRevealTiming {
    static let pillarCount = 4
    static let palaceCount = 12
    /// Delay between successive 八字 pillar flips (seconds).
    static let pillarStagger: Double = 0.28
    /// Delay between successive 紫微 palace builds (seconds).
    static let palaceStagger: Double = 0.09
    /// Pause after all pillars before 紫微 build starts.
    static let afterPillarsPause: Double = 0.35
    /// Pause after palaces before summary.
    static let afterPalacesPause: Double = 0.4

    /// Radial order: begin at 命宮 (or index 0), then +1 on 地支 clockwise.
    static func radialBuildOrder(palaces: [PalacePayload]) -> [PalacePayload] {
        guard !palaces.isEmpty else { return [] }
        let byBranch = ZiWeiGridLayout.palaceByBranch(palaces)
        let start = palaces.first(where: \.isLife)?.resolvedBranchIndex
            ?? palaces.map(\.resolvedBranchIndex).min()
            ?? 0
        var ordered: [PalacePayload] = []
        for offset in 0..<palaceCount {
            let branch = (start + offset) % palaceCount
            if let palace = byBranch[branch] {
                ordered.append(palace)
            }
        }
        // Append any palaces missing a resolvable branch (defensive).
        let seen = Set(ordered.map(\.index))
        for palace in palaces where !seen.contains(palace.index) {
            ordered.append(palace)
        }
        return ordered
    }

    /// Advance one animation tick from the current phase.
    static func advance(
        from phase: DualChartRevealPhase,
        hasZiWei: Bool,
        reduceMotion: Bool
    ) -> DualChartRevealPhase {
        if reduceMotion {
            switch phase {
            case .loading, .idle, .baziFlip, .ziweiBuild:
                return .summary
            case .summary, .error:
                return phase
            }
        }
        switch phase {
        case .idle, .loading, .error, .summary:
            return phase
        case .baziFlip(let count):
            if count < pillarCount {
                return .baziFlip(visibleCount: count + 1)
            }
            if hasZiWei {
                return .ziweiBuild(visibleCount: 0)
            }
            return .summary
        case .ziweiBuild(let count):
            if count < palaceCount {
                return .ziweiBuild(visibleCount: count + 1)
            }
            return .summary
        }
    }

    /// Delay before the next `advance` call, or `nil` when phase is terminal/waiting.
    static func nextDelay(
        for phase: DualChartRevealPhase,
        hasZiWei: Bool,
        reduceMotion: Bool
    ) -> Double? {
        if reduceMotion { return nil }
        switch phase {
        case .baziFlip(let count):
            if count < pillarCount { return pillarStagger }
            return hasZiWei ? afterPillarsPause : afterPalacesPause
        case .ziweiBuild(let count):
            if count < palaceCount { return palaceStagger }
            return afterPalacesPause
        default:
            return nil
        }
    }
}

/// Orchestrates loading → reveal → summary for onboarding (NS-24).
@MainActor
final class DualChartRevealController: ObservableObject {
    @Published private(set) var phase: DualChartRevealPhase = .idle
    @Published private(set) var content: DualChartRevealContent?
    @Published var reduceMotion: Bool = false

    private var advanceTask: Task<Void, Never>?

    func reset() {
        advanceTask?.cancel()
        advanceTask = nil
        phase = .idle
        content = nil
    }

    /// Begin loading; call `present(content:)` or `fail(_:)` when the chart is ready.
    func beginLoading() {
        advanceTask?.cancel()
        phase = .loading
        content = nil
    }

    func fail(_ message: String) {
        advanceTask?.cancel()
        phase = .error(message: message)
    }

    /// Present chart content and start staged animation (or jump if reduced motion).
    func present(content: DualChartRevealContent) {
        advanceTask?.cancel()
        self.content = content
        if reduceMotion {
            phase = .summary
            return
        }
        phase = .baziFlip(visibleCount: 0)
        scheduleAdvance()
    }

    /// Retry path after error — caller regenerates then calls `present` / `fail`.
    func retryLoading() {
        beginLoading()
    }

    private func scheduleAdvance() {
        advanceTask?.cancel()
        guard let delay = DualChartRevealTiming.nextDelay(
            for: phase,
            hasZiWei: content?.hasZiWei ?? false,
            reduceMotion: reduceMotion
        ) else { return }

        let snapshotPhase = phase
        advanceTask = Task { [weak self] in
            let ns = UInt64(delay * 1_000_000_000)
            try? await Task.sleep(nanoseconds: ns)
            guard !Task.isCancelled, let self else { return }
            guard self.phase == snapshotPhase else { return }
            let next = DualChartRevealTiming.advance(
                from: self.phase,
                hasZiWei: self.content?.hasZiWei ?? false,
                reduceMotion: self.reduceMotion
            )
            self.phase = next
            if case .summary = next { return }
            self.scheduleAdvance()
        }
    }
}
