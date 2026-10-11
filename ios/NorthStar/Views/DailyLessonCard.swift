import SwiftUI

/// Daily 「今日一識」 micro-lesson card (NS-64).
///
/// Finite: one lesson body, one primary CTA (讀完了). Secondary 「學多一點」
/// routes to Explore / glossary. No autoplay video.
struct DailyLessonCard: View {
    let lesson: DailyLesson
    let language: AppPreferencesStore.Language
    let onOpen: () -> Void
    let onComplete: () -> Void
    let onLearnMore: () -> Void

    @State private var completed: Bool
    @State private var didTrackOpen = false

    init(
        lesson: DailyLesson,
        language: AppPreferencesStore.Language = .zhHant,
        initiallyCompleted: Bool? = nil,
        onOpen: @escaping () -> Void,
        onComplete: @escaping () -> Void,
        onLearnMore: @escaping () -> Void
    ) {
        self.lesson = lesson
        self.language = language
        self.onOpen = onOpen
        self.onComplete = onComplete
        self.onLearnMore = onLearnMore
        let done = initiallyCompleted ?? DailyLessonProgressStore.isCompleted(dayKey: lesson.dayKey)
        _completed = State(initialValue: done)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(DailyLessonL10n.string(DailyLessonKeys.title, language: language))
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .tracking(3)
                .accessibilityIdentifier("dailyLesson.title")

            Text(DailyLessonL10n.topicLine(term: displayTerm, language: language))
                .font(NorthStarType.display(22, weight: .medium))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("dailyLesson.topic")

            Text(displayBody)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.88))
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("dailyLesson.body")

            Text(DailyLessonL10n.string(DailyLessonKeys.reflectionFrame, language: language))
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .accessibilityIdentifier("dailyLesson.reflection")

            // Exactly one primary CTA — complete the finite lesson.
            Button(action: handlePrimary) {
                Text(
                    DailyLessonL10n.string(
                        completed ? DailyLessonKeys.primaryCTADone : DailyLessonKeys.primaryCTA,
                        language: language
                    )
                )
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .disabled(completed)
            .accessibilityIdentifier("dailyLesson.primaryCTA")
            .accessibilityLabel(
                DailyLessonL10n.string(
                    completed ? DailyLessonKeys.primaryCTADone : DailyLessonKeys.primaryCTA,
                    language: .en
                )
            )

            // Secondary — glossary / Explore (not primary).
            Button(action: onLearnMore) {
                Text(DailyLessonL10n.string(DailyLessonKeys.learnMore, language: language))
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarGold.opacity(0.9))
                    .underline()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("dailyLesson.learnMore")
            .accessibilityLabel(DailyLessonL10n.string(DailyLessonKeys.learnMore, language: .en))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
        .accessibilityIdentifier("dailyLesson.card")
        .accessibilityElement(children: .contain)
        .onAppear {
            guard !didTrackOpen else { return }
            didTrackOpen = true
            onOpen()
        }
    }

    private var displayTerm: String {
        if language == .en, let termEn = lesson.termEn, !termEn.isEmpty {
            return termEn
        }
        return lesson.termZh
    }

    private var displayBody: String {
        if language == .en, let bodyEn = lesson.bodyEn, !bodyEn.isEmpty {
            return bodyEn
        }
        return lesson.bodyZh
    }

    private func handlePrimary() {
        guard !completed else { return }
        DailyLessonProgressStore.markCompleted(dayKey: lesson.dayKey)
        completed = true
        onComplete()
    }
}
