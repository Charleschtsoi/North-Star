import SwiftUI

/// Explore 命理學堂 — glossary categories + 八字 vs 紫微 guide (NS-47).
struct GlossaryAcademyView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @StateObject private var service: GlossaryService
    @State private var catalog: GlossaryCatalogDTO?
    @State private var appear = false
    @State private var loadError: String?

    init(client: APIClient) {
        _service = StateObject(wrappedValue: GlossaryService(client: client))
    }

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    if let catalog {
                        comparisonGuide(catalog.guides)
                        section(title: "八字基礎", system: "bazi", catalog: catalog)
                        section(title: "紫微基礎", system: "ziwei", catalog: catalog)
                    } else if loadError != nil {
                        Text("詞條暫時無法載入。先用離線目錄。")
                            .font(NorthStarType.body(14))
                            .foregroundStyle(Color.northStarParchment.opacity(0.6))
                    } else {
                        Text("整理詞條…")
                            .font(NorthStarType.body(14))
                            .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 8)
                .padding(.bottom, 48)
            }
        }
        .navigationTitle("命理學堂")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("explore.glossary.academy")
        .task {
            service.configure(client: environment.apiClient)
            await load()
            withAnimation(.easeOut(duration: 0.55)) { appear = true }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("命理學堂")
                .font(NorthStarType.display(30))
                .foregroundStyle(Color.northStarParchment)
            Text("把盤上的字，變成你讀得懂的語言。")
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                .opacity(appear ? 1 : 0)
        }
    }

    @ViewBuilder
    private func comparisonGuide(_ guides: [GlossaryGuideDTO]) -> some View {
        if let guide = guides.first(where: { $0.id == "bazi_vs_ziwei" }) ?? guides.first {
            NavigationLink {
                GlossaryEntryView(entryKey: guide.entryKey, titleHint: guide.titleZh)
                    .environmentObject(environment)
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    Text(guide.titleZh)
                        .font(NorthStarType.display(22))
                        .foregroundStyle(Color.northStarParchment)
                    Text(guide.summaryZh)
                        .font(NorthStarType.body(15))
                        .foregroundStyle(Color.northStarParchment.opacity(0.72))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(Color.northStarCinnabar.opacity(0.45), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("explore.glossary.compare")
        }
    }

    private func section(title: String, system: String, catalog: GlossaryCatalogDTO) -> some View {
        let items = catalog.categories.filter { $0.system == system }
        return VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(2)
            ForEach(items) { cat in
                NavigationLink {
                    GlossaryEntryView(entryKey: cat.entryKey, titleHint: cat.titleZh)
                        .environmentObject(environment)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(cat.titleZh)
                            .font(NorthStarType.display(20))
                            .foregroundStyle(Color.northStarParchment)
                        Text(cat.summaryZh)
                            .font(NorthStarType.body(14))
                            .foregroundStyle(Color.northStarParchment.opacity(0.65))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("explore.glossary.category.\(cat.id)")
            }
        }
        .opacity(appear ? 1 : 0)
    }

    private func load() async {
        do {
            catalog = try await service.catalog()
            loadError = nil
        } catch {
            catalog = GlossaryService.localFallbackCatalog
            loadError = error.localizedDescription
        }
    }
}

/// Single glossary Markdown entry screen (NS-47 + NS-69 return / dual nudge + NS-149 close).
struct GlossaryEntryView: View {
    let entryKey: String
    var titleHint: String = ""
    /// When true, show 「回到我的盤」 (chart → Explore handoff return).
    var showsReturnToChart: Bool = false
    var onReturnToChart: (() -> Void)? = nil

    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var preferences: AppPreferencesStore
    @EnvironmentObject private var handoff: ChartExploreHandoffStore
    @Environment(\.dismiss) private var dismiss
    @State private var entry: GlossaryEntryDTO?
    @State private var loading = true
    @State private var activeKey: String = ""
    @State private var dualPartnerKey: String?
    @State private var openedAt = Date()
    @ObservedObject private var depthPreference = ProgressiveExplain.DepthPreference.shared

    private var language: AppPreferencesStore.Language {
        preferences.language == .en ? .en : .zhHant
    }

    private var entryContext: ExploreSessionClose.EntryContext {
        showsReturnToChart ? .chart : .explore
    }

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    if loading && entry == nil {
                        Text(entry?.titleZh ?? titleHint)
                            .font(NorthStarType.display(28))
                            .foregroundStyle(Color.northStarParchment)
                        Text("載入詞條…")
                            .font(NorthStarType.body(14))
                            .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    } else if let entry {
                        // NS-134 — 白話 first; 「想學再說」 expands 術語 in place.
                        ProgressiveExplainCard(
                            content: ProgressiveExplain.fromGlossary(
                                key: entry.key,
                                titleZh: entry.titleZh,
                                bodyPlain: Self.plainBody(from: entry.bodyMd),
                                systemHint: entry.system,
                                placementZh: glossaryPlacementHint(for: entry.key),
                                exploreModuleId: ChartExploreCatalog.term(forKey: entry.key)?.exploreModuleId
                            ),
                            language: language,
                            depthPreference: depthPreference,
                            onExpand: { system in
                                // NS-135 — NS-134 glossary expand marks the term learned.
                                LearnedTermStore.markLearned(entry.key)
                                AnalyticsService.shared.trackExplainExpand(
                                    surface: "glossary",
                                    glossaryKey: entry.key,
                                    system: system?.rawValue
                                )
                            },
                            onOpenGlossary: nil,
                            onOpenExplorePath: { _ in
                                // Already on Explore — telemetry only (NS-68 path stays on home).
                                AnalyticsService.shared.trackExplainReturnExplore24h(
                                    surface: "glossary",
                                    glossaryKey: entry.key
                                )
                            },
                            onDisappearCard: { seconds in
                                AnalyticsService.shared.trackExplainTimeOnCard(
                                    surface: "glossary",
                                    seconds: seconds
                                )
                            }
                        )
                        .accessibilityIdentifier("explore.glossary.progressive")
                    } else {
                        Text(titleHint)
                            .font(NorthStarType.display(28))
                            .foregroundStyle(Color.northStarParchment)
                        // Calm stub — never error spam (NS-69).
                        Text(ChartExploreHandoffL10n.missingStub(language: preferences.language))
                            .font(NorthStarType.body(15))
                            .foregroundStyle(Color.northStarParchment.opacity(0.65))
                            .accessibilityIdentifier("explore.glossary.missingStub")
                    }

                    // Optional dual nudge — once per key, user-initiated (NS-69).
                    if showsReturnToChart, handoff.shouldOfferDualToggle(for: entryKey) {
                        Button {
                            if let partner = handoff.toggleDualExplain(for: entryKey) {
                                dualPartnerKey = partner
                            }
                        } label: {
                            Text(dualToggleLabel)
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(Color.northStarCinnabar.opacity(0.9))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("explore.handoff.dualToggle")
                    }

                    if showsReturnToChart {
                        Button {
                            onReturnToChart?()
                        } label: {
                            Text(ChartExploreHandoffL10n.returnCTA(language: preferences.language))
                                .font(NorthStarType.caption(13))
                                .foregroundStyle(Color.northStarGold.opacity(0.95))
                                .underline()
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 8)
                        .accessibilityIdentifier("explore.handoff.returnToChart")
                    }

                    // NS-149 — primary 「這一頁夠了」 returns to Explore / 命盤 entry context.
                    ExploreSessionFooter(
                        language: language,
                        onEnough: handleEnough,
                        enoughAccessibilityId: "explore.glossary.enoughCTA"
                    )
                }
                .padding(22)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("explore.glossary.entry")
        .onAppear { openedAt = Date() }
        .task(id: entryKey) {
            activeKey = entryKey
            dualPartnerKey = nil
            await loadEntry(key: entryKey)
        }
        .task(id: dualPartnerKey) {
            guard let dualPartnerKey else { return }
            activeKey = dualPartnerKey
            await loadEntry(key: dualPartnerKey)
        }
    }

    private func handleEnough() {
        AnalyticsService.shared.trackExplorePageClose(
            surface: ExploreSessionClose.Surface.glossary.analyticsValue,
            entryContext: entryContext.analyticsValue,
            secondsOpen: ExploreSessionClose.elapsedSeconds(since: openedAt),
            glossaryKey: activeKey.isEmpty ? entryKey : activeKey
        )
        if showsReturnToChart {
            // Return to 命盤 entry context (NS-69 handoff) — never push next lesson.
            onReturnToChart?()
        } else {
            dismiss()
        }
    }

    private var dualToggleLabel: String {
        let partner = ChartExploreCatalog.term(forKey: entryKey)?.dualGlossaryKey ?? ""
        if partner.hasPrefix("bazi.") { return ChartExploreCatalog.dualBaziZh }
        return ChartExploreCatalog.dualZiweiZh
    }

    /// Optional 「在你的盤」 crumb from the chart→Explore return bookmark (NS-69/NS-134).
    private func glossaryPlacementHint(for key: String) -> String? {
        guard let ctx = handoff.pendingChartReturn else { return nil }
        let related = ctx.glossaryKey == key
            || key.hasPrefix(ctx.glossaryKey)
            || ctx.glossaryKey.hasPrefix(key)
        guard related else { return nil }
        let id = ctx.highlight.id.trimmingCharacters(in: .whitespacesAndNewlines)
        return id.isEmpty ? nil : id
    }

    private func loadEntry(key: String) async {
        loading = true
        let service = GlossaryService(client: environment.apiClient)
        entry = try? await service.entry(key: key)
        loading = false
    }

    /// Lightweight Markdown → plain text for SwiftUI Text (no full MD engine).
    static func plainBody(from markdown: String) -> String {
        var lines: [String] = []
        for raw in markdown.split(separator: "\n", omittingEmptySubsequences: false) {
            var line = String(raw)
            if line.hasPrefix("#") {
                line = line.replacingOccurrences(of: #"^#+\s*"#, with: "", options: .regularExpression)
            }
            line = line.replacingOccurrences(of: "**", with: "")
            line = line.replacingOccurrences(of: "| --- |", with: "")
            if line.trimmingCharacters(in: .whitespaces).hasPrefix("|") {
                line = line
                    .replacingOccurrences(of: "|", with: " ")
                    .replacingOccurrences(of: "  ", with: " ")
                    .trimmingCharacters(in: .whitespaces)
            }
            lines.append(line)
        }
        return lines.joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Chart-tap secondary CTA → Explore learn for a term's `glossary_key` (NS-47 / NS-69).
///
/// Single CTA: 「了解這個概念」. Uses tab handoff (not in-sheet NavigationLink)
/// so Explore can expose 「回到我的盤」 with chart mode + highlight restore.
struct GlossaryLearnMoreLink: View {
    let term: String
    var systemHint: String? = nil
    var label: String = ChartExploreCatalog.learnCTAZh

    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var navigation: AppNavigationStore
    @EnvironmentObject private var chartSystems: ChartSystemStore
    @EnvironmentObject private var handoff: ChartExploreHandoffStore
    @Environment(\.dismiss) private var dismiss
    @State private var entryKey: String?
    @State private var ready = false

    var body: some View {
        Group {
            if ready {
                // Always show one secondary CTA — missing CMS → calm Explore stub.
                Button(action: openExploreHandoff) {
                    linkLabel
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chart.glossary.learn_more")
            } else {
                Text(label)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.5))
            }
        }
        .task(id: "\(term)|\(systemHint ?? "")") {
            ready = false
            entryKey = nil
            let service = GlossaryService(client: environment.apiClient)
            if let resolved = try? await service.resolve(term: term, system: systemHint),
               resolved.found,
               let key = resolved.entryKey {
                entryKey = key
            } else {
                entryKey = Self.localKey(for: term, system: systemHint)
            }
            ready = true
        }
    }

    private var linkLabel: some View {
        HStack(spacing: 6) {
            Text(label)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
            Image(systemName: "arrow.right")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Color.northStarCinnabar)
        }
        .padding(.top, 4)
    }

    private func openExploreHandoff() {
        let catalogTerm = ChartExploreCatalog.resolve(
            displayTerm: term,
            systemHint: systemHint,
            glossaryKey: entryKey
        )
        let key = catalogTerm?.glossaryKey ?? entryKey ?? "missing.\(term)"
        let highlight = catalogTerm?.highlight ?? .generic(term)
        let system = catalogTerm?.chartSystem ?? chartSystems.selected
        handoff.openExploreFromChart(
            glossaryKey: key,
            titleHint: catalogTerm?.titleZh ?? term,
            chartSystem: system,
            highlight: highlight,
            offersDualNudge: catalogTerm?.offersDualNudge ?? false
        )
        dismiss()
        navigation.selectedTab = .explore
    }

    static func localKey(for term: String, system: String?) -> String? {
        ChartExploreCatalog.localKey(for: term, system: system)
    }
}
