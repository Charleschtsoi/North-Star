import Combine
import Foundation
import SwiftUI

/// Shared runtime configuration loaded from Info.plist / process environment.
final class AppEnvironment: ObservableObject {
    enum Stage: String, CaseIterable {
        case dev
        case staging
        case prod
    }

    @Published private(set) var stage: Stage
    @Published private(set) var apiBaseURL: URL
    @Published private(set) var healthStatus: HealthStatus = .unknown
    @Published var chart: DualChartResponse?
    @Published var isGeneratingChart = false
    @Published var chartError: String?

    let apiClient: APIClient

    var apiReachable: Bool {
        if case .healthy = healthStatus { return true }
        return false
    }

    enum HealthStatus: Equatable {
        case unknown
        case checking
        case healthy(service: String, env: String)
        case unhealthy(message: String)
    }

    init(stage: Stage, apiBaseURL: URL, apiClient: APIClient? = nil) {
        self.stage = stage
        self.apiBaseURL = apiBaseURL
        self.apiClient = apiClient ?? APIClient(baseURL: apiBaseURL)
    }

    static func bootstrap() -> AppEnvironment {
        let stage = Stage(rawValue: Bundle.main.apiEnvironment) ?? .dev
        let base = URL(string: Bundle.main.apiBaseURLString)
            ?? URL(string: "http://127.0.0.1:8000")!
        return AppEnvironment(stage: stage, apiBaseURL: base)
    }

    @MainActor
    func refreshHealth() async {
        healthStatus = .checking
        do {
            let payload = try await apiClient.fetchHealth()
            healthStatus = .healthy(service: payload.service, env: payload.env)
        } catch {
            healthStatus = .unhealthy(message: error.localizedDescription)
        }
    }

    @MainActor
    func generateChart(for profile: LocalUserProfile) async -> Bool {
        isGeneratingChart = true
        chartError = nil
        defer { isGeneratingChart = false }
        do {
            let response = try await apiClient.generateChart(profile.makeGenerateRequest())
            chart = response
            if let data = try? JSONEncoder().encode(response) {
                profile.cachedChartJSON = data
            }
            healthStatus = .healthy(service: "BeiChen", env: stage.rawValue)
            return true
        } catch {
            chartError = error.localizedDescription
            if case .unknown = healthStatus {
                healthStatus = .unhealthy(message: error.localizedDescription)
            }
            return false
        }
    }

    /// Best-effort chart sync after offline onboarding — never blocks UX.
    @MainActor
    func syncChartIfPossible(for profile: LocalUserProfile) async {
        loadCachedChart(from: profile)
        await refreshHealth()
        guard apiReachable else { return }
        _ = await generateChart(for: profile)
    }

    func loadCachedChart(from profile: LocalUserProfile) {
        guard chart == nil, let data = profile.cachedChartJSON else { return }
        if let cached = try? JSONDecoder().decode(DualChartResponse.self, from: data) {
            chart = cached
        }
    }
}

private extension Bundle {
    var apiEnvironment: String {
        (object(forInfoDictionaryKey: "API_ENVIRONMENT") as? String) ?? "dev"
    }

    var apiBaseURLString: String {
        (object(forInfoDictionaryKey: "API_BASE_URL") as? String) ?? "http://127.0.0.1:8000"
    }
}
