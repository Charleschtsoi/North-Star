import Foundation
import Combine

/// Loads premium 雙盤 cross-analysis reports (NS-45).
@MainActor
final class CrossAnalysisStore: ObservableObject {
    @Published private(set) var report: CrossAnalysisResponseDTO?
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published var showPaywall = false

    private var client: APIClient
    private var accessTokenProvider: () -> String?

    init(
        client: APIClient,
        accessTokenProvider: @escaping () -> String? = { nil }
    ) {
        self.client = client
        self.accessTokenProvider = accessTokenProvider
    }

    func configure(
        client: APIClient,
        accessTokenProvider: @escaping () -> String?
    ) {
        self.client = client
        self.accessTokenProvider = accessTokenProvider
    }

    func load(
        chart: DualChartResponse?,
        identity: DualIdentitySummary?,
        isPremium: Bool
    ) async {
        errorMessage = nil
        guard isPremium else {
            showPaywall = true
            report = nil
            return
        }
        guard let token = accessTokenProvider(), !token.isEmpty else {
            errorMessage = "請先登入以載入雙盤對讀。"
            return
        }
        isLoading = true
        defer { isLoading = false }
        let body = CrossAnalysisRequestBuilder.build(chart: chart, identity: identity)
        do {
            report = try await client.fetchCrossAnalysis(body, accessToken: token)
            showPaywall = false
        } catch let APIClientError.badStatus(code, _) where code == 402 {
            showPaywall = true
            report = nil
        } catch {
            errorMessage = "雙盤對讀暫時無法載入，稍後再試。"
        }
    }
}
