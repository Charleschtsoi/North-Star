import Foundation
import Combine

/// Chat turn for Explore 「問問你的盤」 (NS-44).
struct ExploreQAMessage: Identifiable, Equatable, Sendable {
    enum Role: String, Sendable {
        case user
        case assistant
    }

    let id: UUID
    let role: Role
    let text: String
    let citations: [ExploreQACitationDTO]
    let systemsCited: [String]

    init(
        id: UUID = UUID(),
        role: Role,
        text: String,
        citations: [ExploreQACitationDTO] = [],
        systemsCited: [String] = []
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.citations = citations
        self.systemsCited = systemsCited
    }
}

/// Session store for Explore conversational Q&A (NS-44).
///
/// Free tier: limited daily questions (server-enforced). Premium (`deep_ai`): unlimited.
@MainActor
final class ExploreQAStore: ObservableObject {
    @Published private(set) var messages: [ExploreQAMessage] = []
    @Published private(set) var quota: ExploreQAQuotaDTO?
    @Published private(set) var isSending = false
    @Published var draft = ""
    @Published var errorMessage: String?
    @Published var showPaywall = false

    private var client: APIClient
    private var accessTokenProvider: () -> String?
    private var conversationId = UUID().uuidString

    init(client: APIClient, accessTokenProvider: @escaping () -> String? = { nil }) {
        self.client = client
        self.accessTokenProvider = accessTokenProvider
    }

    func configure(client: APIClient, accessTokenProvider: @escaping () -> String?) {
        self.client = client
        self.accessTokenProvider = accessTokenProvider
    }

    func refreshQuota() async {
        guard let token = accessTokenProvider() else { return }
        do {
            quota = try await client.fetchQAQuota(accessToken: token)
        } catch {
            // Quota is advisory; chat can still attempt and handle 402.
        }
    }

    /// Build chart facts from dual identity + optional focus terms.
    static func chartFacts(
        identity: DualIdentitySummary?,
        palaceFocus: String? = nil,
        starFocus: String? = nil,
        pillarsSummary: String? = nil,
        shishen: String? = nil
    ) -> ExploreQAChartFacts {
        ExploreQAChartFacts(
            dayMaster: identity?.dayMaster,
            pillarsSummary: pillarsSummary,
            shishen: shishen,
            mingGongStars: identity.map { DualIdentitySummary.mingLabel(from: $0.mingGongStars) },
            palaceFocus: palaceFocus,
            starFocus: starFocus,
            dualIdentity: identity?.summary
        )
    }

    func send(facts: ExploreQAChartFacts, locale: String = "zh-TW") async {
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isSending else { return }

        if let quota, quota.isExhausted {
            showPaywall = true
            errorMessage = "今日免費提問次數已用完，升級星命版可無限提問。"
            return
        }

        guard let token = accessTokenProvider() else {
            errorMessage = "請先登入後再提問。"
            return
        }

        isSending = true
        errorMessage = nil
        draft = ""
        messages.append(ExploreQAMessage(role: .user, text: question))

        do {
            let body = ExploreQARequestBody(
                question: question,
                chartFacts: facts,
                locale: locale,
                conversationId: conversationId
            )
            let response = try await client.askExploreQA(body, accessToken: token)
            quota = response.quota
            messages.append(
                ExploreQAMessage(
                    role: .assistant,
                    text: response.answer,
                    citations: response.citations,
                    systemsCited: response.systemsCited
                )
            )
        } catch let APIClientError.badStatus(code, detail) where code == 402 {
            showPaywall = true
            errorMessage = detail?.isEmpty == false
                ? detail
                : "今日免費提問次數已用完，升級星命版可無限提問。"
            draft = question
            if messages.last?.role == .user {
                messages.removeLast()
            }
        } catch {
            errorMessage = "暫時無法回答，請稍後再試。"
            draft = question
            if messages.last?.role == .user {
                messages.removeLast()
            }
        }

        isSending = false
    }
}
