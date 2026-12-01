import SwiftUI
import SwiftData

/// 命盤 — dual summary + 八字/紫微 toggle (Co-Star restraint × 水墨).
///
/// NS-27: segmented [八字] | [紫微] driven by session-scoped `ChartSystemStore`
/// with a smooth content transition between systems.
struct ChartHomeView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var activeProfileStore: ActiveProfileStore
    @EnvironmentObject private var chartSystems: ChartSystemStore
    @EnvironmentObject private var entitlements: EntitlementStore
    @EnvironmentObject private var navigation: AppNavigationStore
    @EnvironmentObject private var handoff: ChartExploreHandoffStore
    @Query private var profiles: [LocalUserProfile]
    @EnvironmentObject private var preferences: AppPreferencesStore
    @State private var appear = false
    @State private var lastBirthFingerprint: String = ""
    /// NS-69 — highlight id restored from Explore 「回到我的盤」.
    @State private var restoredHighlight: ChartHighlightTarget?
    /// NS-126 — optional 「接在…之後」 cue; refreshes on appear / clear.
    @State private var morningCue: String? = MorningStackCue.load()
    @StateObject private var crossAnalysisStore = CrossAnalysisStore(
        client: APIClient(baseURL: URL(string: "http://127.0.0.1:8000")!)
    )

    private var profile: LocalUserProfile? { activeProfileStore.resolve(from: profiles) }

    /// 雙盤 identity always at top of 命盤 (NS-26).
    private var dualIdentity: DualIdentitySummary? {
        DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: profile.flatMap { NatalBaZiCaster.resolve(for: $0, cachedChart: environment.chart) },
            profile: profile
        )
    }

    /// NS-60 — one-tap morning ritual on first post-onboarding surface (命盤 Home).
    private var morningRitual: MorningRitualModel {
        MorningRitualModel.resolve(
            hasProfile: profile != nil,
            isGeneratingChart: environment.isGeneratingChart,
            chartError: environment.chartError,
            identity: dualIdentity,
            hasBirthData: profile.map { $0.birthYear > 0 } ?? false
        )
    }

    /// NS-63 — daypart identity greeting for Home.
    private var identityGreeting: IdentityGreetingModel {
        IdentityGreetingModel.resolve(identity: dualIdentity)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 28) {
                        header
                        // NS-63 — reusable 日主·命宮 daypart greeting (Home surface).
                        IdentityGreetingView(
                            model: identityGreeting,
                            animateOnAppear: false
                        )
                        .opacity(appear ? 1 : 0)
                        .offset(y: appear ? 0 : 6)
                        .accessibilityIdentifier("identityGreeting.surface.home")
                        // NS-60 — primary 「今日指引」 CTA (deep-links to NS-32 Daily).
                        // NS-126 — optional cue line only when set (no empty placeholder).
                        MorningRitualCTA(
                            model: morningRitual,
                            cueLine: MorningStackCue.homeLine(
                                cue: morningCue,
                                language: preferences.language
                            ),
                            onOpenDaily: openMorningRitual
                        )
                            .opacity(appear ? 1 : 0)
                        // Spec §3.3 — 雙盤 Summary Card always visible at top.
                        if let dualIdentity {
                            DualIdentityCard(identity: dualIdentity, appear: appear)
                            // NS-108 — palace-sensitive 命盤 surfaces note unknown 時辰.
                            if let honesty = BirthTimeConfidenceBannerModel.from(
                                precisionRaw: profile?.birthTimePrecision,
                                showsRefineCTA: true
                            ) {
                                BirthTimeConfidenceBanner(
                                    model: honesty,
                                    onSoftRefine: {
                                        AnalyticsService.shared.trackOnboardingDingpanInviteTap(
                                            source: "chart"
                                        )
                                        navigation.selectedTab = .profile
                                    }
                                )
                                .padding(.top, 8)
                                .accessibilityIdentifier("chart.birthTime.confidence")
                            }
                            crossAnalysisEntry(identity: dualIdentity)
                        }
                        if let restoredHighlight {
                            Text("回到焦點 · \(restoredHighlight.id)")
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(Color.northStarGold)
                                .accessibilityIdentifier("chart.handoff.highlight")
                        }
                        if let chart = environment.chart {
                            ChartSystemSegmentedControl(store: chartSystems)
                            chartSystemContent(chart)
                                .id(chartSystems.selected)
                                .transition(ChartSystem.contentTransition)
                        } else if let profile {
                            offline(profile)
                        }
                        if let err = environment.chartError, environment.chart == nil {
                            Text(err)
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(Color.northStarCinnabar)
                        }
                    }
                    .padding(22)
                    .padding(.bottom, 40)
                    .opacity(appear ? 1 : 0)
                    .offset(y: appear ? 0 : 12)
                    .animation(ChartSystem.transitionAnimation, value: chartSystems.selected)
                }
            }
            .navigationBarHidden(true)
            .task {
                withAnimation(.easeOut(duration: 0.7)) { appear = true }
                lastBirthFingerprint = birthFingerprint
                morningCue = MorningStackCue.load()
                // NS-50 — land on 命盤 counts as chart_view for the active system.
                chartSystems.trackCurrentChartView()
                applyPendingChartReturn()
                if let profile {
                    await environment.syncChartIfPossible(for: profile)
                }
            }
            .onChange(of: handoff.pendingChartReturn?.glossaryKey) { _, _ in
                applyPendingChartReturn()
            }
            .onChange(of: navigation.selectedTab) { _, tab in
                if tab == .charts {
                    morningCue = MorningStackCue.load()
                    applyPendingChartReturn()
                }
            }
            .onChange(of: birthFingerprint) { _, newValue in
                // Re-resolve identity when birth fields change (定盤 / profile edits).
                guard !newValue.isEmpty,
                      !lastBirthFingerprint.isEmpty,
                      newValue != lastBirthFingerprint
                else {
                    lastBirthFingerprint = newValue
                    return
                }
                lastBirthFingerprint = newValue
                guard let profile else { return }
                Task { await environment.applyBirthDataChange(on: profile) }
            }
        }
    }

    /// NS-69 — restore chart mode + highlight after Explore handoff.
    private func applyPendingChartReturn() {
        guard let context = handoff.consumeChartReturn() else { return }
        chartSystems.select(context.chartSystem)
        restoredHighlight = context.highlight
    }

    /// NS-45 — entry to premium 雙盤對讀 under the identity card.
    private func crossAnalysisEntry(identity: DualIdentitySummary) -> some View {
        NavigationLink {
            CrossAnalysisView(store: crossAnalysisStore, identity: identity)
                .environmentObject(environment)
                .environmentObject(entitlements)
                .environmentObject(activeProfileStore)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("雙盤對讀")
                        .font(NorthStarType.body(16))
                        .foregroundStyle(Color.northStarParchment)
                    Text("財運 · 事業 · 感情 · 健康")
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.85))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(Color.northStarCinnabar.opacity(0.8))
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("chart.crossAnalysis.entry")
    }

    @ViewBuilder
    private func chartSystemContent(_ chart: DualChartResponse) -> some View {
        switch chartSystems.selected {
        case .bazi:
            baziSection(chart.bazi)
                .accessibilityIdentifier("chartSystem.content.八字")
        case .ziwei:
            ziweiSection(chart.ziwei)
                .accessibilityIdentifier("chartSystem.content.紫微")
        }
    }

    /// Triggers identity refresh when birth data that affects 排盤 changes.
    private var birthFingerprint: String {
        profile.map { DualIdentitySummary.birthFingerprint(for: $0) } ?? ""
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text("命盤")
                    .font(NorthStarType.display(34))
                    .foregroundStyle(Color.northStarParchment)
                Text("八字 + 紫微")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                    .tracking(2)
            }
            Spacer()
            Button("同步") { Task { await regenerate() } }
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarCinnabar)
                .disabled(environment.isGeneratingChart || profile == nil)
        }
    }

    private func offline(_ profile: LocalUserProfile) -> some View {
        let natal = NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart)
        return VStack(alignment: .leading, spacing: 16) {
            Text(natal == nil ? "雙盤尚未同步" : "離線八字")
                .font(NorthStarType.display(28))
                .foregroundStyle(Color.northStarParchment)
            Text("每日指引已依生日排盤。連線後點「同步」，可升級完整八字細項與紫微十二宮。")
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.75))
                .lineSpacing(5)

            if let natal {
                // NS-28 interactive 八字 (offline / pre-sync).
                BaZiInteractiveChartView(
                    natal: natal,
                    gender: profile.gender,
                    birthYear: profile.birthYear,
                    birthMonth: profile.birthMonth,
                    birthDay: profile.birthDay,
                    birthHour: profile.birthHour,
                    birthMinute: profile.birthMinute
                )
                NatalLifeBriefSection(brief: NatalLifeBriefEngine.brief(for: natal))
                    .padding(.top, 12)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("出生摘要")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    .tracking(2)
                Text("\(profile.birthYear).\(profile.birthMonth).\(profile.birthDay)  \(String(format: "%02d:%02d", profile.birthHour, profile.birthMinute))")
                    .font(NorthStarType.display(22, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                Text("\(profile.cityNameZh)  ·  \(profile.gender == "male" ? "男" : "女")")
                    .font(NorthStarType.body(14))
                    .foregroundStyle(Color.northStarParchment.opacity(0.7))
            }
            .padding(.top, 8)
            Text(environment.chartSyncLabel)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
            if environment.isGeneratingChart {
                ProgressView("排盤中…")
                    .tint(Color.northStarCinnabar)
                    .foregroundStyle(Color.northStarParchment)
            }
        }
    }

    private func baziSection(_ bazi: BaziChartPayload) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            if let profile,
               let natal = NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart) {
                // NS-28 interactive 八字 chart view.
                BaZiInteractiveChartView(
                    natal: natal,
                    gender: profile.gender,
                    birthYear: profile.birthYear,
                    birthMonth: profile.birthMonth,
                    birthDay: profile.birthDay,
                    birthHour: profile.birthHour,
                    birthMinute: profile.birthMinute,
                    apiFiveElementRatios: bazi.elementStrength?.fiveElements?.ratiosZh,
                    lunarLabelZh: bazi.birth?.lunar?.labelZh,
                    dayMasterStrengthLabelZh: bazi.elementStrength?.strengthLabelZh
                )
            }
            if let profile,
               let brief = NatalLifeBriefEngine.brief(for: profile, cachedChart: environment.chart) {
                NatalLifeBriefSection(brief: brief)
                    .padding(.top, 4)
            }
        }
    }

    private func ziweiSection(_ ziwei: ZiWeiChartPayload) -> some View {
        // NS-29 grid + NS-30 四化 overlay toggles / 三易合一.
        let yearStem = environment.chart?.bazi.labels.year.first.map(String.init)
            ?? profile.flatMap { NatalBaZiCaster.resolve(for: $0, cachedChart: environment.chart)?.yearStem }
            ?? "甲"
        let gender = profile?.gender ?? "male"
        let birthYear = profile?.birthYear ?? 1990
        let bundle = SiHuaOverlayEngine.buildBundle(
            ziwei: ziwei,
            yearStemZh: yearStem,
            gender: gender,
            birthYear: birthYear
        )
        return ZiWeiPalaceGridView(
            ziwei: ziwei,
            overlayBundle: bundle,
            yearStemZh: yearStem,
            gender: gender,
            birthYear: birthYear
        )
    }

    @MainActor
    private func regenerate() async {
        guard let profile else { return }
        _ = await environment.generateChart(for: profile)
    }

    /// NS-60 — track `morning_ritual_tap` and deep-link to Daily (NS-32 / NS-77 day key).
    /// NS-126 — when cue is set, also fire `morning_cue_home_tap` (no raw cue PII).
    private func openMorningRitual() {
        let model = morningRitual
        AnalyticsService.shared.trackMorningRitualTap(
            phase: model.phase.rawValue,
            hasIdentity: model.identityChip != nil
        )
        if let cue = morningCue ?? MorningStackCue.load() {
            AnalyticsService.shared.trackMorningCueHomeTap(cue: cue)
        }
        _ = navigation.open(url: MorningRitualModel.dailyDeepLink)
    }
}
