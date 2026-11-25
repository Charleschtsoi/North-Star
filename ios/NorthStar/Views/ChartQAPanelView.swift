import SwiftUI

/// Collapsible finite 「問問你的盤」 panel (NS-120).
///
/// Placed under Explore lessons, chart tap-explain, or Daily term chips.
/// Max 3 turns per entry, then calm close. Offline canned fallback when
/// network / AI is unavailable.
struct ChartQAPanelView: View {
    let entryId: String
    let entryKind: ChartQASession.EntryKind
    let facts: ChartQAFactsDTO
    var contextKey: String? = nil
    var language: AppPreferencesStore.Language = .zhHant
    var isPremium: Bool = false
    var accessToken: String? = nil
    var apiClient: APIClient? = nil
    var onExploreLessonHint: (() -> Void)? = nil

    @State private var expanded = false
    @State private var draft = ""
    @State private var turns: [ChartQASession.Turn] = []
    @State private var sessionDone = false
    @State private var isSending = false
    @State private var errorMessage: String?
    @State private var didTrackShown = false

    private var turnIndexNext: Int { turns.count + 1 }
    private var turnsRemaining: Int { max(0, ChartQASession.maxTurnsPerEntry - turns.count) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: toggleExpanded) {
                HStack {
                    Text(language == .en ? ChartQASession.titleEn : ChartQASession.titleZh)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold)
                        .tracking(1.5)
                    Spacer()
                    Text(
                        expanded
                            ? (language == .en ? ChartQASession.collapseEn : ChartQASession.collapseZh)
                            : (language == .en ? ChartQASession.expandEn : ChartQASession.expandZh)
                    )
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.55))
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("chartQA.toggle")

            if expanded {
                if turns.isEmpty && !sessionDone {
                    Text(language == .en ? ChartQASession.placeholderEn : ChartQASession.placeholderZh)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarParchment.opacity(0.45))
                        .accessibilityIdentifier("chartQA.placeholderHint")
                }

                ForEach(turns) { turn in
                    turnBlock(turn)
                }

                if sessionDone {
                    Text(language == .en ? ChartQASession.closeEn : ChartQASession.closeZh)
                        .font(NorthStarType.body(14))
                        .foregroundStyle(Color.northStarGold.opacity(0.9))
                        .accessibilityIdentifier("chartQA.close")
                } else {
                    composer
                    if turnsRemaining > 0 && !turns.isEmpty {
                        Text(
                            String(
                                format: language == .en
                                    ? ChartQASession.remainingFormatEn
                                    : ChartQASession.remainingFormatZh,
                                turnsRemaining
                            )
                        )
                        .font(NorthStarType.caption(11))
                        .foregroundStyle(Color.northStarParchment.opacity(0.45))
                    }
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarCinnabar)
                        .accessibilityIdentifier("chartQA.error")
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(Color.northStarParchment.opacity(0.05))
        )
        .accessibilityIdentifier("chartQA.panel")
        .onAppear {
            guard !didTrackShown else { return }
            didTrackShown = true
            AnalyticsService.shared.trackChartQAShown(
                entryKind: entryKind.rawValue,
                entryId: entryId,
                contextKey: contextKey
            )
        }
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField(
                language == .en ? ChartQASession.placeholderEn : ChartQASession.placeholderZh,
                text: $draft,
                axis: .vertical
            )
            .lineLimit(1...3)
            .font(NorthStarType.body(15))
            .foregroundStyle(Color.northStarParchment)
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(Color.northStarGold.opacity(0.3), lineWidth: 1)
            )
            .disabled(isSending || sessionDone)
            .accessibilityIdentifier("chartQA.input")

            Button {
                Task { await send() }
            } label: {
                Text(language == .en ? ChartQASession.sendEn : ChartQASession.sendZh)
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(
                        draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSending
                            ? Color.northStarParchment.opacity(0.3)
                            : Color.northStarCinnabar
                    )
            }
            .disabled(
                draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    || isSending
                    || sessionDone
            )
            .accessibilityIdentifier("chartQA.send")
        }
    }

    private func turnBlock(_ turn: ChartQASession.Turn) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(turn.question)
                .font(NorthStarType.body(14))
                .foregroundStyle(Color.northStarParchment.opacity(0.75))
            Text(turn.answer)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.92))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("chartQA.answer.\(turn.turnIndex)")
            if turn.offline {
                Text(language == .en ? ChartQASession.offlineBadgeEn : ChartQASession.offlineBadgeZh)
                    .font(NorthStarType.caption(10))
                    .foregroundStyle(Color.northStarGold.opacity(0.7))
            }
            if !turn.citations.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(language == .en ? ChartQASession.citationHeaderEn : ChartQASession.citationHeaderZh)
                        .font(NorthStarType.caption(10))
                        .foregroundStyle(Color.northStarGold.opacity(0.7))
                    ForEach(turn.citations.prefix(4)) { cite in
                        Text("\(systemLabel(cite.system)) · \(cite.label)：\(cite.value)")
                            .font(NorthStarType.caption(11))
                            .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    }
                }
                .accessibilityIdentifier("chartQA.citations.\(turn.turnIndex)")
            }
            if turn.answer.contains(ChartQASession.insufficientZh)
                || turn.answer.contains(ChartQASession.insufficientEn),
               let onExploreLessonHint {
                Button(action: onExploreLessonHint) {
                    Text(language == .en ? "Open Explore lesson" : "看看相關的課")
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold)
                        .underline()
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chartQA.exploreHint")
            }
        }
        .padding(.vertical, 4)
    }

    private func toggleExpanded() {
        expanded.toggle()
    }

    private func systemLabel(_ system: String) -> String {
        switch system {
        case "bazi": return "八字"
        case "ziwei": return "紫微"
        case "dual": return "雙盤"
        default: return system
        }
    }

    @MainActor
    private func send() async {
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isSending, !sessionDone else { return }
        guard turnIndexNext <= ChartQASession.maxTurnsPerEntry else {
            sessionDone = true
            return
        }

        if ChartQASession.localQuotaRemaining(isPremium: isPremium) <= 0 {
            errorMessage = language == .en
                ? ChartQASession.quotaExhaustedEn
                : ChartQASession.quotaExhaustedZh
            AnalyticsService.shared.trackChartQAQuota(
                entryKind: entryKind.rawValue,
                isPremium: isPremium
            )
            return
        }

        isSending = true
        errorMessage = nil
        draft = ""
        let topic = ChartQASession.classifyTopic(question: question, contextKey: contextKey)
        AnalyticsService.shared.trackChartQAAsk(
            entryKind: entryKind.rawValue,
            entryId: entryId,
            topic: topic,
            turnIndex: turnIndexNext
        )

        let response: ChartQAResponseDTO
        if let client = apiClient, let token = accessToken, !token.isEmpty {
            do {
                let body = ChartQARequestBody(
                    question: question,
                    chartFacts: facts,
                    locale: language == .en ? "en" : "zh-TW",
                    entryId: entryId,
                    entryKind: entryKind.rawValue,
                    turnIndex: turnIndexNext,
                    contextKey: contextKey,
                    preferOffline: false
                )
                response = try await client.askChartQA(body, accessToken: token)
            } catch {
                response = ChartQASession.offlineAnswer(
                    question: question,
                    facts: facts,
                    entryId: entryId,
                    turnIndex: turnIndexNext,
                    language: language,
                    contextKey: contextKey
                )
            }
        } else {
            response = ChartQASession.offlineAnswer(
                question: question,
                facts: facts,
                entryId: entryId,
                turnIndex: turnIndexNext,
                language: language,
                contextKey: contextKey
            )
        }

        ChartQASession.assertSafe(response.answerZh)
        ChartQASession.consumeLocalQuota(isPremium: isPremium)

        let answer = language == .en ? response.answerEn : response.answerZh
        turns.append(
            ChartQASession.Turn(
                question: question,
                answer: answer,
                citations: response.citations,
                topic: response.topic,
                offline: response.offline,
                turnIndex: response.turnIndex
            )
        )
        AnalyticsService.shared.trackChartQAAnswer(
            entryKind: entryKind.rawValue,
            entryId: entryId,
            topic: response.topic,
            turnIndex: response.turnIndex,
            offline: response.offline,
            grounded: response.grounded
        )

        if response.sessionDone || turns.count >= ChartQASession.maxTurnsPerEntry {
            sessionDone = true
            AnalyticsService.shared.trackChartQADone(
                entryKind: entryKind.rawValue,
                entryId: entryId,
                turns: turns.count
            )
        }

        isSending = false
    }
}
