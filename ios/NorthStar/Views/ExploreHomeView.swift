import SwiftUI
import SwiftData

/// Explore tab — first-open 「從你的盤開始」 landing + progressive path (NS-94 / NS-68).
///
/// First-run (`explore_lessons_completed == 0`): dedicated anti-feed landing.
/// After dismiss: calm stub. After ≥1 complete: path progress + secondary ask/glossary.
/// Phase 3 易經 stub (NS-52) stays a quiet secondary entry on the populated surface.
struct ExploreHomeView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var activeProfileStore: ActiveProfileStore
    @EnvironmentObject private var entitlements: EntitlementStore
    @EnvironmentObject private var navigation: AppNavigationStore
    @EnvironmentObject private var preferences: AppPreferencesStore
    @EnvironmentObject private var chartSystems: ChartSystemStore
    @EnvironmentObject private var handoff: ChartExploreHandoffStore
    @Query private var profiles: [LocalUserProfile]

    @StateObject private var qaStore = ExploreQAStore(
        client: APIClient(baseURL: URL(string: "http://127.0.0.1:8000")!)
    )
    @State private var showChat = false
    @State private var appear = false
    @State private var pathRows: [ExplorePathRow] = ExplorePathProgressStore.rows()
    @State private var landingContent: ExploreLandingContent = ExploreLandingBuilder.make(identity: nil)
    @State private var landingVariant: ExploreLandingVariant = .firstRun
    @State private var activeLesson: ExplorePathLesson?
    @State private var showLesson = false
    /// NS-106 — step / scroll restore when opening via 「接著上次」 or mid-leave.
    @State private var lessonResumeStep: Int = 0
    @State private var lessonResumeScroll: Double = 0
    /// NS-69 — glossary learn surface opened from chart handoff.
    @State private var handoffEntryKey: String?
    @State private var handoffTitleHint: String = ""
    @State private var showHandoffEntry = false
    @State private var didTrackFirstOpen = false
    @State private var didTrackResumeShown = false
    /// NS-148 — 「同一件事 · 兩種說法」 bridge detail.
    @State private var activeBridgeCard: DualThemeBridge.Card?
    @State private var showBridgeDetail = false
    @State private var bridgeNudgeCard: DualThemeBridge.Card?
    @State private var showBridgeNudge = false

    private var profile: LocalUserProfile? { activeProfileStore.resolve(from: profiles) }

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground(accent: .northStarGold)
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 28) {
                        // NS-106 — mid-lesson resume prefers one 「接著上次」 composition
                        // over suggested unlock / path list as the first job.
                        if landingContent.showsResume {
                            ExploreLandingView(
                                content: landingContent,
                                language: preferences.language,
                                onPrimary: {
                                    AnalyticsService.shared.trackExploreResumeTap(
                                        moduleId: landingContent.resumeCursor?.lessonId
                                    )
                                    openResumeStep()
                                },
                                onSecondaryDismiss: {
                                    AnalyticsService.shared.trackExploreRestartTap(
                                        moduleId: landingContent.resumeCursor?.lessonId
                                    )
                                    openRestartFromZero()
                                },
                                onDiscardResume: {
                                    ExploreLessonResumeStore.discard()
                                    didTrackResumeShown = false
                                    refreshLandingState()
                                }
                            )
                            .opacity(appear ? 1 : 0)
                        } else {
                            switch landingVariant {
                            case .firstRun, .dismissedStub:
                                ExploreLandingView(
                                    content: landingContent,
                                    language: preferences.language,
                                    onPrimary: {
                                        AnalyticsService.shared.trackExploreLandingCTA(
                                            moduleId: landingContent.suggestedModuleId?.rawValue
                                        )
                                        openSuggestedLandingStep()
                                    },
                                    onSecondaryDismiss: landingVariant == .firstRun
                                        ? {
                                            AnalyticsService.shared.trackExploreLandingDismiss()
                                            ExploreLandingDismissStore.markDismissed()
                                            refreshLandingState()
                                        }
                                        : nil
                                )
                                .opacity(appear ? 1 : 0)
                            case .pathProgress:
                                header
                                identityLine
                                ExplorePathCard(
                                    rows: pathRows,
                                    language: preferences.language,
                                    onOpen: openModule
                                )
                                .opacity(appear ? 1 : 0)
                                .offset(y: appear ? 0 : 10)
                                // NS-148 — after personal path, before ask/glossary.
                                DualThemeBridgeSection(
                                    language: preferences.language,
                                    onOpen: openBridgeCard
                                )
                                .opacity(appear ? 1 : 0)
                                if showBridgeNudge, let nudge = bridgeNudgeCard {
                                    DualThemeBridgeNudgeView(
                                        next: nudge,
                                        language: preferences.language,
                                        onOpen: {
                                            // NS-149 — nudge accept after explicit close (never chains next).
                                            AnalyticsService.shared.trackExplorePageNudgeAccept(
                                                surface: ExploreSessionClose.Surface.bridge.analyticsValue,
                                                nextId: nudge.themeId.rawValue
                                            )
                                            showBridgeNudge = false
                                            openBridgeCard(nudge)
                                        },
                                        onDismiss: {
                                            showBridgeNudge = false
                                            bridgeNudgeCard = nil
                                        }
                                    )
                                    .opacity(appear ? 1 : 0)
                                }
                                askCard
                                academyCard
                                // Secondary Phase 3 stub — below first-viewport composition.
                                yiJingStubCard
                            }
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 12)
                    .padding(.bottom, 48)
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(isPresented: $showChat) {
                ExploreQAChatView(store: qaStore)
                    .environmentObject(environment)
                    .environmentObject(activeProfileStore)
                    .environmentObject(entitlements)
            }
            .navigationDestination(isPresented: $showLesson) {
                if let lesson = activeLesson {
                    ExploreLessonView(
                        lesson: lesson,
                        facts: chartFacts,
                        language: preferences.language,
                        initiallyCompleted: ExplorePathProgressStore.isCompleted(lesson.id),
                        initialStepIndex: lessonResumeStep,
                        initialScrollOffset: lessonResumeScroll,
                        prefersReturnCopy: handoff.pendingChartReturn != nil,
                        onOpen: {
                            AnalyticsService.shared.trackExploreLessonOpen(moduleId: lesson.id.rawValue)
                        },
                        onComplete: {
                            let dayKey = ExplorePathProgressStore.dayKey()
                            ExplorePathProgressStore.markCompleted(lesson.id)
                            // NS-135 — path complete marks module glossary term as learned.
                            LearnedTermStore.markLearned(lesson.glossaryKey)
                            ExploreNextCuriosityStore.clearBookmarkIfCompleted(lesson.id)
                            _ = ExplorePathProgressStore.syncDailyUnlock(on: dayKey)
                            pathRows = ExplorePathProgressStore.rows(on: dayKey)
                            ExploreLessonResumeStore.clear()
                            didTrackResumeShown = false
                            AnalyticsService.shared.trackExploreLessonComplete(moduleId: lesson.id.rawValue)
                            refreshLandingState()
                        },
                        onSeeOnChart: {
                            // Prefer NS-69 restore when a chart bookmark exists.
                            if handoff.pendingChartReturn != nil {
                                handoff.returnToChart()
                            } else {
                                AnalyticsService.shared.trackExploreLessonToChart(moduleId: lesson.id.rawValue)
                            }
                            // Restore chart system from catalog module mapping when possible.
                            if let term = ChartExploreCatalog.term(forKey: lesson.glossaryKey) {
                                chartSystems.select(term.chartSystem)
                            }
                            navigation.selectedTab = .charts
                        },
                        onProgress: { step, offset in
                            ExploreLessonResumeStore.save(
                                moduleId: lesson.id,
                                stepIndex: step,
                                scrollOffset: offset
                            )
                        }
                    )
                }
            }
            .navigationDestination(isPresented: $showHandoffEntry) {
                if let key = handoffEntryKey {
                    GlossaryEntryView(
                        entryKey: key,
                        titleHint: handoffTitleHint,
                        showsReturnToChart: true,
                        onReturnToChart: {
                            // Capture system before returnToChart analytics; ChartHome consumes highlight.
                            let system = handoff.pendingChartReturn?.chartSystem
                                ?? ChartExploreCatalog.term(forKey: key)?.chartSystem
                                ?? .ziwei
                            handoff.returnToChart()
                            chartSystems.select(system)
                            showHandoffEntry = false
                            navigation.selectedTab = .charts
                        }
                    )
                    .environmentObject(environment)
                    .environmentObject(preferences)
                    .environmentObject(handoff)
                }
            }
            .navigationDestination(isPresented: $showBridgeDetail) {
                if let card = activeBridgeCard {
                    DualThemeBridgeView(
                        card: card,
                        language: preferences.language,
                        natal: bridgeNatalTerms(for: card),
                        onOpenChart: { openBridgeChart(card) },
                        onReturnDaily: { returnBridgeToDaily(card) },
                        onClose: { _ in closeBridgeCard(card) },
                        onOpen: {
                            AnalyticsService.shared.trackExploreBridgeOpen(themeId: card.themeId.rawValue)
                        },
                        onComplete: {
                            AnalyticsService.shared.trackExploreBridgeComplete(themeId: card.themeId.rawValue)
                        },
                        onExpandTerms: {
                            AnalyticsService.shared.trackExplainExpand(
                                surface: "explore_bridge",
                                glossaryKey: card.ziweiTermKeys.first ?? card.themeId.rawValue,
                                system: nil
                            )
                        }
                    )
                }
            }
            .onAppear {
                qaStore.configure(
                    client: environment.apiClient,
                    accessTokenProvider: { environment.authSessionStore.bearerToken }
                )
                let dayKey = ExplorePathProgressStore.dayKey()
                pathRows = ExplorePathProgressStore.rows(on: dayKey)
                refreshLandingState()
                if landingVariant == .firstRun, !didTrackFirstOpen, !landingContent.showsResume {
                    didTrackFirstOpen = true
                    AnalyticsService.shared.trackExploreFirstOpen(
                        identity: landingContent.identityZh
                    )
                }
                if landingContent.showsResume, !didTrackResumeShown {
                    didTrackResumeShown = true
                    AnalyticsService.shared.trackExploreResumeShown(
                        moduleId: landingContent.resumeCursor?.lessonId,
                        stepIndex: landingContent.resumeCursor?.stepIndex
                    )
                }
                withAnimation(.easeOut(duration: 0.7)) { appear = true }
                Task { await qaStore.refreshQuota() }
                presentPendingHandoffIfNeeded()
            }
            .onChange(of: handoff.pendingLearn?.glossaryKey) { _, _ in
                presentPendingHandoffIfNeeded()
            }
        }
        .accessibilityIdentifier("explore.home")
    }

    /// Recompute first-run / stub / path-progress from local progress (NS-94).
    private func refreshLandingState() {
        let dayKey = ExplorePathProgressStore.dayKey()
        pathRows = ExplorePathProgressStore.rows(on: dayKey)
        landingVariant = ExploreLandingBuilder.variant()
        landingContent = ExploreLandingBuilder.make(
            identity: resolvedIdentity,
            language: preferences.language
        )
    }

    /// Primary landing CTA → current NS-68 suggested module.
    private func openSuggestedLandingStep() {
        let id = landingContent.suggestedModuleId
            ?? ExplorePathProgressStore.suggestedModule()
            ?? .twelvePalaces
        openModule(id)
    }

    /// NS-106 — 「接著上次」 opens the saved step (and optional scroll).
    private func openResumeStep() {
        guard let cursor = landingContent.resumeCursor else {
            openSuggestedLandingStep()
            return
        }
        let id = cursor.moduleId
            ?? landingContent.suggestedModuleId
            ?? ExplorePathProgressStore.suggestedModule()
            ?? .twelvePalaces
        openModule(id, stepIndex: cursor.stepIndex, scrollOffset: cursor.scrollOffset)
    }

    /// NS-106 — 「從頭再看」 resets step to 0 for that module only, then opens.
    private func openRestartFromZero() {
        let id = landingContent.resumeCursor?.moduleId
            ?? landingContent.suggestedModuleId
            ?? ExplorePathProgressStore.suggestedModule()
            ?? .twelvePalaces
        ExploreLessonResumeStore.resetStepToStart(moduleId: id)
        openModule(id, stepIndex: 0, scrollOffset: 0)
    }

    /// NS-69 — consume chart→Explore learn request (no automatic multi-hop).
    private func presentPendingHandoffIfNeeded() {
        guard let request = handoff.consumePendingLearn() else { return }
        // Prefer NS-68 path module when catalog maps one; else glossary entry.
        if let moduleId = ChartExploreCatalog.term(forKey: request.glossaryKey)?.exploreModuleId,
           let pathId = ExplorePathModuleId(rawValue: moduleId) {
            lessonResumeStep = 0
            lessonResumeScroll = 0
            activeLesson = ExplorePathLibrary.lesson(for: pathId, facts: chartFacts)
            showLesson = true
            return
        }
        handoffEntryKey = request.glossaryKey
        handoffTitleHint = request.titleHint
        showHandoffEntry = true
    }

    private func openModule(
        _ id: ExplorePathModuleId,
        stepIndex: Int = 0,
        scrollOffset: Double = 0
    ) {
        lessonResumeStep = ExploreLessonStep.clamped(stepIndex)
        lessonResumeScroll = max(scrollOffset, 0)
        activeLesson = ExplorePathLibrary.lesson(for: id, facts: chartFacts)
        showLesson = true
    }

    // MARK: - NS-148 dual-theme bridge

    private func openBridgeCard(_ card: DualThemeBridge.Card) {
        showBridgeNudge = false
        bridgeNudgeCard = nil
        activeBridgeCard = card
        showBridgeDetail = true
    }

    private func bridgeNatalTerms(for card: DualThemeBridge.Card) -> DualThemeBridge.NatalTerms {
        DualThemeBridge.resolveNatalTerms(
            card: card,
            dayMaster: resolvedIdentity?.dayMaster ?? environment.chart?.identity.dayMaster,
            ziweiPalaces: environment.chart?.ziwei.palaces
        )
    }

    private func openBridgeChart(_ card: DualThemeBridge.Card) {
        let handoffTarget = card.chartHandoff
        AnalyticsService.shared.trackExploreBridgeChartToggle(
            themeId: card.themeId.rawValue,
            chartSystem: handoffTarget.chartSystem.rawValue
        )
        handoff.prepareChartReturn(
            glossaryKey: handoffTarget.glossaryKey,
            chartSystem: handoffTarget.chartSystem,
            highlight: handoffTarget.highlight
        )
        chartSystems.select(handoffTarget.chartSystem)
        showBridgeDetail = false
        navigation.selectedTab = .charts
    }

    private func returnBridgeToDaily(_ card: DualThemeBridge.Card) {
        AnalyticsService.shared.trackExploreBridgeDailyReturn(themeId: card.themeId.rawValue)
        showBridgeDetail = false
        activeBridgeCard = nil
        navigation.selectedTab = .daily
    }

    /// Explicit close only — optional adjacent nudge; never opens the next theme by itself.
    private func closeBridgeCard(_ card: DualThemeBridge.Card) {
        showBridgeDetail = false
        activeBridgeCard = nil
        if let nextId = DualThemeBridge.adjacentTheme(after: card.themeId),
           let next = DualThemeBridge.card(for: nextId)
        {
            bridgeNudgeCard = next
            showBridgeNudge = true
            AnalyticsService.shared.trackExploreBridgeNudgeShown(
                themeId: card.themeId.rawValue,
                nextThemeId: nextId.rawValue
            )
        } else {
            bridgeNudgeCard = nil
            showBridgeNudge = false
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Brand.appName)
                .font(NorthStarType.display(34))
                .foregroundStyle(Color.northStarParchment)
            Text("探索")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .tracking(2)
            Text("問問你的盤")
                .font(NorthStarType.display(32))
                .foregroundStyle(Color.northStarParchment)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
        }
    }

    private var identityLine: some View {
        Group {
            if let identity = resolvedIdentity {
                Text(identity.summary)
                    .font(NorthStarType.body(16))
                    .foregroundStyle(Color.northStarParchment.opacity(0.8))
                    .opacity(appear ? 1 : 0)
            } else {
                Text("先完成命盤，再來問自己的座標。")
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.55))
            }
        }
    }

    private var askCard: some View {
        Button {
            showChat = true
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                Text("開始對話")
                    .font(NorthStarType.display(22))
                    .foregroundStyle(Color.northStarParchment)
                Text("用白話問八字與紫微。答案會引用你盤上的事實，不是空話。")
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.72))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Text(quotaLabel)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold)
                    Spacer()
                    Image(systemName: "arrow.right")
                        .foregroundStyle(Color.northStarCinnabar)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(Color.northStarGold.opacity(0.35), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("explore.ask.cta")
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 12)
    }

    private var academyCard: some View {
        NavigationLink {
            GlossaryAcademyView(client: environment.apiClient)
                .environmentObject(environment)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Text("命理學堂")
                    .font(NorthStarType.display(22))
                    .foregroundStyle(Color.northStarParchment)
                Text("干支、十神、十四主星與四化——點開就能讀。詞條在後端更新，不必等發版。")
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.7))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text("進入詞彙")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(Color.northStarParchment.opacity(0.2), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("explore.glossary.cta")
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 14)
    }

    /// NS-52 — Phase 3 易經占卜 placeholder (no draw, not MVP-critical).
    private var yiJingStubCard: some View {
        NavigationLink {
            YiJingStubView()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(YiJingModule.titleZh)
                        .font(NorthStarType.body(17))
                        .foregroundStyle(Color.northStarParchment.opacity(0.85))
                    Spacer()
                    Text("Phase 3")
                        .font(NorthStarType.caption(11))
                        .foregroundStyle(Color.northStarGold.opacity(0.75))
                }
                Text("\(YiJingModule.moduleNameZh) · 起卦與解卦大綱已記錄，正式功能稍後開放。")
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarParchment.opacity(0.5))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(YiJingModule.exploreCTAAccessibilityId)
        .opacity(appear ? 1 : 0)
    }

    private var quotaLabel: String {
        if entitlements.isPremium || qaStore.quota?.isPremium == true {
            return "星命版 · 無限提問"
        }
        if let remaining = qaStore.quota?.remaining, let limit = qaStore.quota?.limit {
            return "今日剩餘 \(remaining)/\(limit)"
        }
        return "免費每日有限提問"
    }

    private var resolvedNatal: NatalBaZi? {
        guard let profile else { return nil }
        if let data = profile.cachedNatalJSON,
           let decoded = try? JSONDecoder().decode(NatalBaZi.self, from: data) {
            return decoded
        }
        return NatalBaZiCaster.cast(from: profile)
    }

    private var resolvedIdentity: DualIdentitySummary? {
        DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: resolvedNatal,
            profile: profile
        )
    }

    /// Chart facts for lessons + NS-121 adjacent curiosity (includes 月柱 when known).
    private var chartFacts: ExploreChartFacts {
        ExploreChartFacts.from(identity: resolvedIdentity, natal: resolvedNatal)
    }
}
