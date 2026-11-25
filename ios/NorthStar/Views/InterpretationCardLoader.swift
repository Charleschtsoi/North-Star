import SwiftUI

/// Loads AI interpretation text into star/palace bottom sheets (NS-38).
struct InterpretationCardLoader: View {
    let target: String
    var starNameZh: String? = nil
    let palaceNameZh: String
    let palaceBranchZh: String
    var brightnessZh: String? = nil
    var sihuaKindZh: String? = nil
    var starsSummary: String? = nil

    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var preferences: AppPreferencesStore
    @State private var text: String = ""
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
                Text(text)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.92))
                    .lineSpacing(5)
                    .accessibilityIdentifier("ziwei.interpretation.text")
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
            text = locale == "en" ? response.textEn : response.textZh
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
            text = locale == "en" ? fallback.textEn : fallback.textZh
            fromCache = false
        }
        loading = false
    }
}
