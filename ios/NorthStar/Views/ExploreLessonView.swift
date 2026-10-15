import SwiftUI

/// Finite Explore path lesson detail (NS-68).
///
/// Opens with my-chart grounding, ends at 「學完了」— no autoplay of the next module.
struct ExploreLessonView: View {
    let lesson: ExplorePathLesson
    let language: AppPreferencesStore.Language
    let initiallyCompleted: Bool
    let onOpen: () -> Void
    let onComplete: () -> Void
    let onSeeOnChart: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var completed: Bool
    @State private var didTrackOpen = false

    init(
        lesson: ExplorePathLesson,
        language: AppPreferencesStore.Language = .zhHant,
        initiallyCompleted: Bool = false,
        onOpen: @escaping () -> Void,
        onComplete: @escaping () -> Void,
        onSeeOnChart: @escaping () -> Void
    ) {
        self.lesson = lesson
        self.language = language
        self.initiallyCompleted = initiallyCompleted
        self.onOpen = onOpen
        self.onComplete = onComplete
        self.onSeeOnChart = onSeeOnChart
        _completed = State(initialValue: initiallyCompleted)
    }

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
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

                    Text(lesson.body(language: language))
                        .font(NorthStarType.body(15))
                        .foregroundStyle(Color.northStarParchment.opacity(0.85))
                        .lineSpacing(6)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("exploreLesson.body")

                    Text(lesson.close(language: language))
                        .font(NorthStarType.caption(13))
                        .foregroundStyle(Color.northStarParchment.opacity(0.55))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("exploreLesson.close")

                    // Primary finite end — no autoplay next lesson.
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

                    // Optional peek on 命盤 — secondary, user-initiated.
                    Button(action: handleSeeOnChart) {
                        Text(ExplorePathL10n.string(ExplorePathKeys.seeOnChart, language: language))
                            .font(NorthStarType.caption(13))
                            .foregroundStyle(Color.northStarGold.opacity(0.9))
                            .underline()
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("exploreLesson.seeOnChart")
                }
                .padding(.horizontal, 22)
                .padding(.top, 16)
                .padding(.bottom, 48)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("exploreLesson.screen")
        .onAppear {
            guard !didTrackOpen else { return }
            didTrackOpen = true
            onOpen()
        }
    }

    private func handleDone() {
        guard !completed else { return }
        completed = true
        onComplete()
        // Stay on end state — do not push the next lesson.
    }

    private func handleSeeOnChart() {
        onSeeOnChart()
        dismiss()
    }
}
