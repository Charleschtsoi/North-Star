import SwiftUI

/// Finite Explore path lesson detail (NS-68 / NS-106 resume / NS-107 locate / NS-121 / NS-149).
///
/// Opens with my-chart grounding, optional locate practice, ends at 「學完了」—
/// no autoplay of the next module. Mid-leave / 「這一頁夠了」 persists step index
/// for 「接著上次」. After complete: one 「下一個好奇」 nudge (bookmark tomorrow, never chain).
struct ExploreLessonView: View {
    let lesson: ExplorePathLesson
    let facts: ExploreChartFacts
    let language: AppPreferencesStore.Language
    let initiallyCompleted: Bool
    /// NS-106 — restore to this step when resuming.
    let initialStepIndex: Int
    /// NS-106 — optional scroll offset within the restored step.
    let initialScrollOffset: Double
    let onOpen: () -> Void
    let onComplete: () -> Void
    let onSeeOnChart: () -> Void
    /// NS-106 — persist progress when leaving before 「學完了」.
    let onProgress: (Int, Double) -> Void
    /// When true, CTA reads 「回到我的盤」 (NS-69 restore path).
    var prefersReturnCopy: Bool = false

    @Environment(\.dismiss) private var dismiss
    @State private var completed: Bool
    @State private var didTrackOpen = false
    @State private var currentStepIndex: Int
    @State private var scrollOffset: Double
    /// NS-121 — at most one post-complete curiosity card.
    @State private var curiosityNudge: ExploreNextCuriosityNudge?
    @State private var showCuriosity: Bool
    @State private var didTrackCuriosityShown = false
    @State private var openedAt = Date()

    init(
        lesson: ExplorePathLesson,
        facts: ExploreChartFacts = ExploreChartFacts(dayMaster: "", mingGongStars: []),
        language: AppPreferencesStore.Language = .zhHant,
        initiallyCompleted: Bool = false,
        initialStepIndex: Int = 0,
        initialScrollOffset: Double = 0,
        prefersReturnCopy: Bool = false,
        onOpen: @escaping () -> Void,
        onComplete: @escaping () -> Void,
        onSeeOnChart: @escaping () -> Void,
        onProgress: @escaping (Int, Double) -> Void = { _, _ in }
    ) {
        self.lesson = lesson
        self.facts = facts
        self.language = language
        self.initiallyCompleted = initiallyCompleted
        self.initialStepIndex = ExploreLessonStep.clamped(initialStepIndex)
        self.initialScrollOffset = max(initialScrollOffset, 0)
        self.prefersReturnCopy = prefersReturnCopy
        self.onOpen = onOpen
        self.onComplete = onComplete
        self.onSeeOnChart = onSeeOnChart
        self.onProgress = onProgress
        _completed = State(initialValue: initiallyCompleted)
        _currentStepIndex = State(initialValue: ExploreLessonStep.clamped(initialStepIndex))
        _scrollOffset = State(initialValue: max(initialScrollOffset, 0))
        // Re-open of an already-completed lesson: never re-stack a nudge.
        _showCuriosity = State(initialValue: false)
        _curiosityNudge = State(initialValue: nil)
    }

    private var returnLabel: String {
        if prefersReturnCopy {
            return ChartExploreHandoffL10n.returnCTA(language: language)
        }
        return ExplorePathL10n.string(ExplorePathKeys.seeOnChart, language: language)
    }

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        Text(language == .en ? lesson.titleEn : lesson.titleZh)
                            .font(NorthStarType.display(28))
                            .foregroundStyle(Color.northStarParchment)
                            .accessibilityIdentifier("exploreLesson.title")

                        Text(ExplorePathL10n.string(ExplorePathKeys.sessionHint, language: language))
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(Color.northStarGold.opacity(0.85))
                            .tracking(1)

                        Text(lesson.grounding(language: language))
                            .font(NorthStarType.body(16))
                            .foregroundStyle(Color.northStarParchment.opacity(0.9))
                            .lineSpacing(5)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("exploreLesson.grounding")
                            .id(ExploreLessonStep.grounding.anchorId)
                            .onAppear { markStep(.grounding) }

                        Text(lesson.body(language: language))
                            .font(NorthStarType.body(15))
                            .foregroundStyle(Color.northStarParchment.opacity(0.85))
                            .lineSpacing(6)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("exploreLesson.body")
                            .id(ExploreLessonStep.body.anchorId)
                            .onAppear { markStep(.body) }

                        Text(lesson.close(language: language))
                            .font(NorthStarType.caption(13))
                            .foregroundStyle(Color.northStarParchment.opacity(0.55))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("exploreLesson.close")
                            .id(ExploreLessonStep.close.anchorId)
                            .onAppear { markStep(.close) }

                        // NS-107 — optional guided locate before 「學完了」 (skippable).
                        if let locate = lesson.locate {
                            ExploreLocatePracticeView(
                                step: locate,
                                facts: facts,
                                language: language,
                                onShown: {
                                    markStep(.locate)
                                    AnalyticsService.shared.trackExploreLocateShown(
                                        moduleId: lesson.id.rawValue,
                                        system: locate.system.rawValue,
                                        targetKey: locate.targetKey
                                    )
                                },
                                onSuccess: {
                                    markStep(.locate)
                                    // NS-135 — locate practice marks the term learned.
                                    LearnedTermStore.markLearned(
                                        LearnedTermStore.termIdForLocate(
                                            targetKey: locate.targetKey,
                                            moduleGlossaryKey: lesson.glossaryKey
                                        )
                                    )
                                    AnalyticsService.shared.trackExploreLocateSuccess(
                                        moduleId: lesson.id.rawValue,
                                        targetKey: locate.targetKey
                                    )
                                },
                                onSkip: {
                                    markStep(.locate)
                                    AnalyticsService.shared.trackExploreLocateSkip(
                                        moduleId: lesson.id.rawValue,
                                        targetKey: locate.targetKey
                                    )
                                },
                                onDualPeek: {
                                    AnalyticsService.shared.trackExploreLocateDualPeek(
                                        moduleId: lesson.id.rawValue,
                                        dualKey: locate.dualGlossaryKey
                                    )
                                }
                            )
                            .id(ExploreLessonStep.locate.anchorId)
                            .onAppear { markStep(.locate) }
                        }

                        // NS-120 — finite 「問問你的盤」 follow-up (max 3 turns).
                        ChartQAPanelView(
                            entryId: "explore.\(lesson.id.rawValue)",
                            entryKind: .exploreLesson,
                            facts: ChartQAFactsDTO(
                                dayMaster: facts.dayMaster.isEmpty ? nil : facts.dayMaster,
                                mingGongStars: facts.mingGongLabel.isEmpty ? nil : facts.mingGongLabel,
                                dualIdentity: {
                                    let dm = facts.dayMaster.trimmingCharacters(in: .whitespacesAndNewlines)
                                    let ming = facts.mingGongLabel
                                    if dm.isEmpty && ming.isEmpty { return nil }
                                    if dm.isEmpty { return ming }
                                    if ming.isEmpty { return dm }
                                    return "\(dm) · \(ming)"
                                }()
                            ),
                            contextKey: lesson.id.rawValue,
                            language: language
                        )
                        .accessibilityIdentifier("exploreLesson.chartQA")

                        // NS-68 path graduation — separate from page-level NS-149 close.
                        // Always available even if locate was skipped (NS-107).
                        Button(action: handleDone) {
                            Text(
                                ExplorePathL10n.string(
                                    completed ? ExplorePathKeys.doneState : ExplorePathKeys.doneCTA,
                                    language: language
                                )
                            )
                        }
                        .buttonStyle(NorthStarPrimaryButtonStyle())
                        .disabled(completed)
                        .accessibilityIdentifier("exploreLesson.doneCTA")

                        // NS-121 — single 「下一個好奇」 below completion (dismissible; no auto-chain).
                        if completed, showCuriosity, let curiosityNudge {
                            ExploreNextCuriosityView(
                                nudge: curiosityNudge,
                                language: language,
                                onBookmark: { handleCuriosityBookmark(curiosityNudge) },
                                onDismiss: { handleCuriosityDismiss(curiosityNudge) }
                            )
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                            .onAppear { trackCuriosityShownIfNeeded(curiosityNudge) }
                        }

                        // NS-149 — page-level 「這一頁夠了」: ends this page, updates NS-106
                        // resume when mid-path, returns to Explore — never auto-opens next.
                        ExploreSessionFooter(
                            language: language,
                            onEnough: completed ? handlePageEnoughAfterComplete : handlePageEnough,
                            enoughAccessibilityId: "exploreLesson.enoughCTA"
                        )

                        // Optional peek / return to 命盤 — secondary, user-initiated (NS-68 / NS-69).
                        Button(action: handleSeeOnChart) {
                            Text(returnLabel)
                                .font(NorthStarType.caption(13))
                                .foregroundStyle(Color.northStarGold.opacity(0.9))
                                .underline()
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier(prefersReturnCopy ? "explore.handoff.returnToChart" : "exploreLesson.seeOnChart")
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 16)
                    .padding(.bottom, 48)
                    .background(
                        GeometryReader { geo in
                            Color.clear.preference(
                                key: ExploreLessonScrollOffsetKey.self,
                                value: Double(-geo.frame(in: .named("exploreLessonScroll")).minY)
                            )
                        }
                    )
                }
                .coordinateSpace(name: "exploreLessonScroll")
                .onPreferenceChange(ExploreLessonScrollOffsetKey.self) { value in
                    scrollOffset = max(value, 0)
                }
                .onAppear {
                    restoreScroll(using: proxy)
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("exploreLesson.screen")
        .onAppear {
            openedAt = Date()
            guard !didTrackOpen else { return }
            didTrackOpen = true
            onOpen()
        }
        .onDisappear {
            persistIfNeeded()
        }
    }

    private func markStep(_ step: ExploreLessonStep) {
        // Only advance (never shrink) so leaving mid-body keeps body as resume point.
        if step.rawValue > currentStepIndex {
            currentStepIndex = step.rawValue
        }
    }

    private func restoreScroll(using proxy: ScrollViewProxy) {
        let step = ExploreLessonStep(rawValue: currentStepIndex) ?? .grounding
        // Defer one run-loop so ScrollViewReader has laid out anchors.
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: 0.25)) {
                proxy.scrollTo(step.anchorId, anchor: .top)
            }
        }
        // initialScrollOffset is recorded for persistence contracts; anchor restore
        // covers the primary resume path without fighting preference updates.
        _ = initialScrollOffset
    }

    private func persistIfNeeded() {
        guard !completed else { return }
        onProgress(currentStepIndex, scrollOffset)
    }

    private func handleDone() {
        guard !completed else { return }
        completed = true
        onComplete()
        // Stay on end state — do not push the next lesson.
        // NS-121 — at most one nudge per completed lesson; never auto-chain.
        presentCuriosityIfNeeded()
    }

    /// NS-149 — mid-path page close: update NS-106 resume, return to Explore landing.
    private func handlePageEnough() {
        AnalyticsService.shared.trackExplorePageClose(
            surface: ExploreSessionClose.Surface.lesson.analyticsValue,
            entryContext: ExploreSessionClose.EntryContext.lesson.analyticsValue,
            secondsOpen: ExploreSessionClose.elapsedSeconds(since: openedAt),
            glossaryKey: lesson.id.rawValue
        )
        persistIfNeeded()
        dismiss()
    }

    /// NS-149 — after 「學完了」, 「這一頁夠了」 simply leaves (resume already cleared).
    private func handlePageEnoughAfterComplete() {
        AnalyticsService.shared.trackExplorePageClose(
            surface: ExploreSessionClose.Surface.lesson.analyticsValue,
            entryContext: ExploreSessionClose.EntryContext.explore.analyticsValue,
            secondsOpen: ExploreSessionClose.elapsedSeconds(since: openedAt),
            glossaryKey: lesson.id.rawValue
        )
        dismiss()
    }

    private func presentCuriosityIfNeeded() {
        guard !ExploreNextCuriosityStore.wasResolved(lesson.id) else { return }
        let nudge = ExploreNextCuriosityBuilder.make(after: lesson.id, facts: facts)
        curiosityNudge = nudge
        showCuriosity = true
    }

    private func trackCuriosityShownIfNeeded(_ nudge: ExploreNextCuriosityNudge) {
        guard !didTrackCuriosityShown else { return }
        didTrackCuriosityShown = true
        AnalyticsService.shared.trackExploreCuriosityShown(
            moduleId: lesson.id.rawValue,
            kind: nudge.kind.rawValue,
            nextModuleId: nudge.nextLessonId?.rawValue,
            placementKey: nudge.placementKey
        )
    }

    private func handleCuriosityBookmark(_ nudge: ExploreNextCuriosityNudge) {
        if let next = nudge.nextLessonId {
            ExploreNextCuriosityStore.bookmark(next)
        }
        ExploreNextCuriosityStore.markResolved(lesson.id)
        AnalyticsService.shared.trackExploreCuriosityBookmark(
            moduleId: lesson.id.rawValue,
            nextModuleId: nudge.nextLessonId?.rawValue,
            placementKey: nudge.placementKey
        )
        AnalyticsService.shared.trackExplorePageNudgeAccept(
            surface: ExploreSessionClose.Surface.lesson.analyticsValue,
            nextId: nudge.nextLessonId?.rawValue
        )
        withAnimation(.easeOut(duration: 0.25)) {
            showCuriosity = false
        }
        // Never auto-start the next lesson — stay on completed end state.
    }

    private func handleCuriosityDismiss(_ nudge: ExploreNextCuriosityNudge) {
        ExploreNextCuriosityStore.markResolved(lesson.id)
        AnalyticsService.shared.trackExploreCuriosityDismiss(
            moduleId: lesson.id.rawValue,
            kind: nudge.kind.rawValue
        )
        withAnimation(.easeOut(duration: 0.25)) {
            showCuriosity = false
        }
    }

    private func handleSeeOnChart() {
        persistIfNeeded()
        onSeeOnChart()
        dismiss()
    }
}

/// Preference key for vertical scroll offset inside Explore lesson (NS-106).
private struct ExploreLessonScrollOffsetKey: PreferenceKey {
    static var defaultValue: Double = 0
    static func reduce(value: inout Double, nextValue: () -> Double) {
        value = nextValue()
    }
}
