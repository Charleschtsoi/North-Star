import Combine
import Foundation

/// Client-side freemium entitlement state synced to `premium_until` (NS-42).
///
/// StoreKit purchase validation arrives in NS-43; until then the soft paywall
/// can stub-grant locally and push `premium_until` to the backend.
@MainActor
final class EntitlementStore: ObservableObject {
    @Published private(set) var snapshot: EntitlementDTO = .freeFallback
    @Published private(set) var isSyncing = false
    @Published var lastError: String?

    private let apiClient: APIClient
    private let authSessionStore: AuthSessionStore

    var isPremium: Bool { snapshot.isPremium }
    var monthlyPriceDisplay: String { snapshot.monthlyPriceDisplay }

    init(
        apiClient: APIClient,
        authSessionStore: AuthSessionStore = .shared
    ) {
        self.apiClient = apiClient
        self.authSessionStore = authSessionStore
    }

    func allows(_ feature: PremiumFeature) -> Bool {
        snapshot.allows(feature.rawValue)
    }

    func allows(_ featureKey: String) -> Bool {
        snapshot.allows(featureKey)
    }

    /// Pull latest entitlement from the API when signed in.
    func refresh() async {
        guard let token = authSessionStore.bearerToken else {
            snapshot = .freeFallback
            return
        }
        isSyncing = true
        lastError = nil
        defer { isSyncing = false }
        do {
            snapshot = try await apiClient.fetchEntitlements(accessToken: token)
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// Soft-paywall CTA stub — grants 30 days and syncs `premium_until` (billing in NS-43).
    func activateSoftPremiumStub(days: Int = 30) async {
        let until = Calendar.current.date(byAdding: .day, value: days, to: Date())
        await sync(premiumUntil: until, source: "client_stub")
    }

    /// Alias for SoftPaywallView CTA.
    func activateSoftPremiumStubForPreview(days: Int = 30) async {
        await activateSoftPremiumStub(days: days)
    }

    func clearPremium() async {
        await sync(premiumUntil: nil, source: "client_stub")
    }

    /// Alias used by AppEnvironment.logout.
    func resetToFree() async {
        await clearPremium()
    }

    private func sync(premiumUntil: Date?, source: String) async {
        guard let token = authSessionStore.bearerToken else {
            applyLocal(premiumUntil: premiumUntil)
            return
        }
        isSyncing = true
        lastError = nil
        defer { isSyncing = false }
        do {
            let body = EntitlementSyncRequestDTO(premiumUntil: premiumUntil, source: source)
            snapshot = try await apiClient.syncEntitlements(body, accessToken: token)
        } catch {
            lastError = error.localizedDescription
            applyLocal(premiumUntil: premiumUntil)
        }
    }

    private func applyLocal(premiumUntil: Date?) {
        let active = premiumUntil.map { $0 > Date() } ?? false
        var next = EntitlementDTO.freeFallback
        next.isPremium = active
        next.premiumUntil = premiumUntil
        next.plan = active ? "premium" : "free"
        if active {
            next.unlockedFeatures = next.freeFeatures + next.premiumFeatures
        }
        snapshot = next
    }
}
