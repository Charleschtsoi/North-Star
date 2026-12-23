import Foundation
import Combine

/// Coordinates finite Explore ↔ 命盤 handoffs (NS-69).
///
/// Chart sheets open Explore with a stable `glossary_key` and a return bookmark.
/// Explore 「回到我的盤」 restores chart mode + highlight. Dual toggle is offered
/// at most once per key per session — never via push.
@MainActor
final class ChartExploreHandoffStore: ObservableObject {
    /// Pending learn surface to present on the Explore tab.
    @Published private(set) var pendingLearn: ChartExploreLearnRequest?
    /// Pending chart restore after 「回到我的盤」.
    @Published private(set) var pendingChartReturn: ChartExploreReturnContext?
    /// Active dual-explain side when the user toggled once.
    @Published private(set) var dualExplainSide: DualExplainSide?
    /// Active glossary key currently shown on Explore (drives dual toggle UI).
    @Published private(set) var activeGlossaryKey: String?

    /// Keys for which the dual nudge was already used this session.
    private var dualToggleConsumedKeys: Set<String> = []
    /// Prevents automatic multi-hop — only user taps advance.
    private(set) var autoHopEnabled: Bool = false

    /// Open Explore learn from a chart detail sheet (single secondary CTA).
    func openExploreFromChart(
        glossaryKey: String,
        titleHint: String,
        chartSystem: ChartSystem,
        highlight: ChartHighlightTarget,
        offersDualNudge: Bool
    ) {
        let context = ChartExploreReturnContext(
            glossaryKey: glossaryKey,
            chartSystem: chartSystem,
            highlight: highlight
        )
        pendingLearn = ChartExploreLearnRequest(
            glossaryKey: glossaryKey,
            titleHint: titleHint,
            returnContext: context,
            offersDualNudge: offersDualNudge
        )
        pendingChartReturn = nil
        activeGlossaryKey = glossaryKey
        dualExplainSide = nil
        AnalyticsService.shared.trackChartToExplore(
            glossaryKey: glossaryKey,
            chartSystem: chartSystem.rawValue
        )
    }

    /// Convenience: resolve display term then open Explore.
    @discardableResult
    func openExploreFromChart(
        displayTerm: String,
        systemHint: String?,
        currentChartSystem: ChartSystem
    ) -> Bool {
        guard let term = ChartExploreCatalog.resolve(
            displayTerm: displayTerm,
            systemHint: systemHint
        ) else {
            // Still hand off with a stub key so Explore shows calm missing copy.
            let stubKey = "missing.\(displayTerm)"
            openExploreFromChart(
                glossaryKey: stubKey,
                titleHint: displayTerm,
                chartSystem: currentChartSystem,
                highlight: .generic(displayTerm),
                offersDualNudge: false
            )
            return true
        }
        openExploreFromChart(
            glossaryKey: term.glossaryKey,
            titleHint: term.titleZh,
            chartSystem: term.chartSystem,
            highlight: term.highlight,
            offersDualNudge: term.offersDualNudge
        )
        return true
    }

    /// Consume pending learn when Explore presents it (no auto chain).
    func consumePendingLearn() -> ChartExploreLearnRequest? {
        let request = pendingLearn
        pendingLearn = nil
        if let request {
            // Keep return bookmark until user taps 回到我的盤.
            pendingChartReturn = request.returnContext
            activeGlossaryKey = request.glossaryKey
        }
        return request
    }

    /// Whether dual 「八字怎麼說 / 紫微怎麼說」 may show for this key.
    func shouldOfferDualToggle(for glossaryKey: String) -> Bool {
        guard let term = ChartExploreCatalog.term(forKey: glossaryKey),
              term.offersDualNudge
        else { return false }
        return !dualToggleConsumedKeys.contains(glossaryKey)
    }

    /// User-initiated dual toggle (once per key). Returns the partner key if any.
    @discardableResult
    func toggleDualExplain(for glossaryKey: String) -> String? {
        guard shouldOfferDualToggle(for: glossaryKey),
              let term = ChartExploreCatalog.term(forKey: glossaryKey),
              let partnerKey = term.dualGlossaryKey
        else { return nil }

        dualToggleConsumedKeys.insert(glossaryKey)
        // If current is ziwei.star.七殺 → partner is bazi → show 八字 side.
        let resolvedSide: DualExplainSide = partnerKey.hasPrefix("bazi.") ? .bazi : .ziwei
        dualExplainSide = resolvedSide
        activeGlossaryKey = partnerKey
        // Refresh return context toward the partner system so 回到我的盤 matches what they read.
        if let partner = ChartExploreCatalog.term(forKey: partnerKey) {
            pendingChartReturn = ChartExploreReturnContext(
                glossaryKey: partner.glossaryKey,
                chartSystem: partner.chartSystem,
                highlight: partner.highlight
            )
        }
        AnalyticsService.shared.trackDualExplainToggle(
            glossaryKey: glossaryKey,
            side: resolvedSide.rawValue
        )
        return partnerKey
    }

    /// Explore → 命盤 handoff with system + highlight (NS-148 bridge / NS-69).
    ///
    /// Sets the return bookmark then mirrors ``returnToChart()`` analytics so
    /// Chart Home can restore highlight after the tab switch.
    func prepareChartReturn(
        glossaryKey: String,
        chartSystem: ChartSystem,
        highlight: ChartHighlightTarget
    ) {
        pendingLearn = nil
        pendingChartReturn = ChartExploreReturnContext(
            glossaryKey: glossaryKey,
            chartSystem: chartSystem,
            highlight: highlight
        )
        activeGlossaryKey = nil
        dualExplainSide = nil
        AnalyticsService.shared.trackExploreToChart(
            glossaryKey: glossaryKey,
            chartSystem: chartSystem.rawValue,
            highlightKind: highlight.kind.rawValue,
            highlightId: highlight.id
        )
    }

    /// 「回到我的盤」 — restore prior chart mode + highlight (user-initiated only).
    func returnToChart() {
        guard let context = pendingChartReturn ?? pendingLearn?.returnContext else {
            // Soft path: still go to charts without highlight.
            pendingLearn = nil
            activeGlossaryKey = nil
            dualExplainSide = nil
            AnalyticsService.shared.trackExploreToChart(glossaryKey: "unknown")
            return
        }
        pendingLearn = nil
        pendingChartReturn = context
        activeGlossaryKey = nil
        dualExplainSide = nil
        AnalyticsService.shared.trackExploreToChart(
            glossaryKey: context.glossaryKey,
            chartSystem: context.chartSystem.rawValue,
            highlightKind: context.highlight.kind.rawValue,
            highlightId: context.highlight.id
        )
    }

    /// Chart Home consumed the highlight restore.
    func consumeChartReturn() -> ChartExploreReturnContext? {
        let context = pendingChartReturn
        pendingChartReturn = nil
        return context
    }

    /// Clear session state (tests / logout).
    func reset() {
        pendingLearn = nil
        pendingChartReturn = nil
        dualExplainSide = nil
        activeGlossaryKey = nil
        dualToggleConsumedKeys.removeAll()
    }
}
