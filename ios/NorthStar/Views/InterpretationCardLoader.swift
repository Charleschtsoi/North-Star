import SwiftUI

/// Loads AI interpretation text into star/palace bottom sheets (NS-38 + NS-134).
///
/// 白話 paints first via ``ProgressiveExplainCard``; 「想學再說」 expands 術語
/// (and optional 八字 lens) in place.
struct InterpretationCardLoader: View {
    let target: String
    var starNameZh: String? = nil
    let palaceNameZh: String
    let palaceBranchZh: String
    var brightnessZh: String? = nil
    var sihuaKindZh: String? = nil
    var starsSummary: String? = nil
    /// Optional 日主 for dual-system 術語 expand (NS-134).
    var dayMasterZh: String? = nil

    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var preferences: AppPreferencesStore
    @ObservedObject private var depthPreference = ProgressiveExplain.DepthPreference.shared
    @State private var text: String = ""
    @State private var textEn: String = ""
    @State private var loading = true
    @State private var fromCache = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("AI 解讀")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    .tracking(2)
                if fromCache {
                    Text("已快取")
                        .font(NorthStarType.caption(11))
                        .foregroundStyle(Color.northStarParchment.opacity(0.45))
                }
            }
            if loading && text.isEmpty {
                Text("整理你的盤勢…")
                    .font(NorthStarType.body(14))
                    .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    .accessibilityIdentifier("ziwei.interpretation.loading")
            } else {
                ProgressiveExplainCard(
                    content: progressiveContent,
                    language: preferences.language == .en ? .en : .zhHant,
                    depthPreference: depthPreference,
                    onExpand: { system in
                        // NS-135 — chart 「想學再說」 marks the term learned for 溫故.
                        LearnedTermStore.markLearned(glossaryTerm)
                        AnalyticsService.shared.trackExplainExpand(
                            surface: "chart_tap",
                            glossaryKey: glossaryTerm,
                            system: system?.rawValue
                        )
                    },
                    onDisappearCard: { seconds in
                        AnalyticsService.shared.trackExplainTimeOnCard(
                            surface: "chart_tap",
                            seconds: seconds
                        )
                    },
                    plainAccessibilityId: "ziwei.interpretation.text"
                )
                .accessibilityIdentifier("ziwei.interpretation.progressive")
            }
            // NS-47 / NS-69: chart tap → Explore learn (single secondary CTA)
            GlossaryLearnMoreLink(
                term: glossaryTerm,
                systemHint: "ziwei",
                label: ChartExploreCatalog.learnCTAZh
            )

            // NS-120 — finite 「問問你的盤」 under chart tap-explain.
            ChartQAPanelView(
                entryId: "chart.\(target).\(glossaryTerm)",
                entryKind: .chartTap,
                facts: ChartQAFactsDTO(
                    mingGongStars: target == "palace" ? palaceNameZh : nil,
                    palaceFocus: palaceNameZh,
                    starFocus: starNameZh,
                    dualIdentity: {
                        if let starNameZh, !starNameZh.isEmpty {
                            return "\(starNameZh) · \(palaceNameZh)"
                        }
                        return palaceNameZh
                    }()
                ),
                contextKey: glossaryTerm,
                language: preferences.language == .en ? .en : .zhHant,
                accessToken: environment.authSessionStore.bearerToken,
                apiClient: environment.apiClient
            )
            .accessibilityIdentifier("ziwei.interpretation.chartQA")
        }
        .padding(.top, 6)
        .task(id: cacheKey) {
            await load()
        }
    }

    private var progressiveContent: ProgressiveExplain.Content {
        var content = ProgressiveExplain.fromChartInterpretation(
            target: target,
            starNameZh: starNameZh,
            palaceNameZh: palaceNameZh,
            plainZh: text.isEmpty
                ? InterpretationService.localFallback(
                    target: target,
                    starNameZh: starNameZh,
                    palaceNameZh: palaceNameZh,
                    palaceBranchZh: palaceBranchZh,
                    brightnessZh: brightnessZh,
                    sihuaKindZh: sihuaKindZh
                ).textZh
                : text,
            plainEn: textEn.isEmpty ? nil : textEn,
            brightnessZh: brightnessZh,
            sihuaKindZh: sihuaKindZh
        )
        if let dayMasterZh, !dayMasterZh.isEmpty {
            content = ProgressiveExplain.withBaziLens(content, dayMasterZh: dayMasterZh)
        }
        return content
    }

    /// Prefer the tapped star; fall back to palace for palace-target sheets.
    private var glossaryTerm: String {
        if target == "star", let starNameZh, !starNameZh.isEmpty {
            return starNameZh
        }
        return palaceNameZh
    }

    private var cacheKey: String {
        [
            target,
            starNameZh ?? "",
            palaceNameZh,
            palaceBranchZh,
            brightnessZh ?? "",
            sihuaKindZh ?? "",
            starsSummary ?? "",
            preferences.language.rawValue,
        ].joined(separator: "|")
    }

    private func load() async {
        loading = true
        let locale = preferences.language == .en ? "en" : "zh-TW"
        let service = InterpretationService(client: environment.apiClient)
        do {
            let response = try await service.interpretation(
                target: target,
                starNameZh: starNameZh,
                palaceNameZh: palaceNameZh,
                palaceBranchZh: palaceBranchZh,
                brightnessZh: brightnessZh,
                sihuaKindZh: sihuaKindZh,
                starsSummary: starsSummary,
                locale: locale
            )
            text = response.textZh
            textEn = response.textEn
            fromCache = response.cached
        } catch {
            let fallback = InterpretationService.localFallback(
                target: target,
                starNameZh: starNameZh,
                palaceNameZh: palaceNameZh,
                palaceBranchZh: palaceBranchZh,
                brightnessZh: brightnessZh,
                sihuaKindZh: sihuaKindZh
            )
            text = fallback.textZh
            textEn = fallback.textEn
            fromCache = false
        }
        loading = false
    }
}
