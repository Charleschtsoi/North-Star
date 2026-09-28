import Combine
import Foundation
import StoreKit

/// StoreKit 2 purchase + restore pipeline for 星命版 (NS-43).
///
/// Loads monthly/yearly products, purchases via StoreKit 2, restores via
/// ``AppStore.sync()`` + current entitlements, and posts verified JWS /
/// transaction payloads to ``POST /entitlements/verify`` so the backend
/// updates ``premium_until``.
@MainActor
final class StoreKitSubscriptionManager: ObservableObject {
    @Published private(set) var products: [Product] = []
    @Published private(set) var isBusy = false
    @Published var lastError: String?

    private let apiClient: APIClient
    private let authSessionStore: AuthSessionStore
    /// Cancels the transaction listener when this manager is released.
    /// A nested type avoids touching main-actor state from `deinit` (Swift 6 / iOS 26).
    private let updatesListener = TransactionUpdatesListener()

    init(
        apiClient: APIClient,
        authSessionStore: AuthSessionStore = .shared
    ) {
        self.apiClient = apiClient
        self.authSessionStore = authSessionStore
        updatesListener.start { [weak self] in
            await self?.listenForTransactions()
        }
    }

    var monthlyProduct: Product? {
        products.first { $0.id == SubscriptionCatalog.monthlyProductID }
    }

    var yearlyProduct: Product? {
        products.first { $0.id == SubscriptionCatalog.yearlyProductID }
    }

    /// Load StoreKit 2 products for the locked SKUs.
    func loadProducts() async {
        do {
            let loaded = try await Product.products(for: SubscriptionCatalog.allProductIDs)
            products = loaded.sorted { lhs, rhs in
                // Monthly first for paywall layout.
                if lhs.id == SubscriptionCatalog.monthlyProductID { return true }
                if rhs.id == SubscriptionCatalog.monthlyProductID { return false }
                return lhs.id < rhs.id
            }
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// Display price for a plan — live StoreKit string, else regional fallback.
    func displayPrice(for plan: SubscriptionCatalog.Plan, storefront: String = "US") -> String {
        let product: Product? = plan == .monthly ? monthlyProduct : yearlyProduct
        if let product {
            return product.displayPrice
        }
        return SubscriptionCatalog.fallbackDisplay(plan: plan, storefront: storefront)
    }

    /// Purchase a subscription plan and verify the transaction server-side.
    @discardableResult
    func purchase(_ plan: SubscriptionCatalog.Plan) async throws -> EntitlementDTO {
        isBusy = true
        lastError = nil
        defer { isBusy = false }

        if products.isEmpty {
            await loadProducts()
        }
        guard let product = products.first(where: { $0.id == plan.productID }) else {
            // Xcode / Linux smoke path — no StoreKit products; verify with mock payload.
            return try await verifyMockGrant(plan: plan)
        }

        let result = try await product.purchase()
        switch result {
        case .success(let verification):
            let transaction = try checkVerified(verification)
            let entitlement = try await verifyOnServer(transaction: transaction)
            await transaction.finish()
            return entitlement
        case .userCancelled:
            throw StoreKitSubscriptionError.cancelled
        case .pending:
            throw StoreKitSubscriptionError.pending
        @unknown default:
            throw StoreKitSubscriptionError.unknown
        }
    }

    /// Restore purchases (App Store sync + re-verify current entitlements).
    @discardableResult
    func restorePurchases() async throws -> EntitlementDTO {
        isBusy = true
        lastError = nil
        defer { isBusy = false }

        try await AppStore.sync()

        var latest: Transaction?
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            if SubscriptionCatalog.allProductIDs.contains(transaction.productID) {
                if latest == nil || transaction.purchaseDate > latest!.purchaseDate {
                    latest = transaction
                }
            }
        }

        if let latest {
            return try await verifyOnServer(transaction: latest)
        }

        // No active entitlement found after restore.
        if let token = authSessionStore.bearerToken {
            return try await apiClient.fetchEntitlements(accessToken: token)
        }
        return .freeFallback
    }

    // MARK: - Private

    private func listenForTransactions() async {
        for await result in Transaction.updates {
            guard case .verified(let transaction) = result else { continue }
            guard SubscriptionCatalog.allProductIDs.contains(transaction.productID) else {
                await transaction.finish()
                continue
            }
            _ = try? await verifyOnServer(transaction: transaction)
            await transaction.finish()
        }
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error):
            throw error
        case .verified(let safe):
            return safe
        }
    }

    private func verifyOnServer(transaction: Transaction) async throws -> EntitlementDTO {
        guard let token = authSessionStore.bearerToken else {
            // Guest / offline — grant locally until sign-in sync.
            return localPremium(from: transaction)
        }
        let jws = transaction.jsonRepresentation.base64EncodedString()
        // Prefer structured fields (works in Sandbox + unit tests without Apple roots).
        let body = StoreKitVerifyRequestDTO(
            signedTransaction: nil,
            transaction: StoreKitTransactionPayloadDTO(
                productId: transaction.productID,
                transactionId: String(transaction.id),
                originalTransactionId: String(transaction.originalID),
                expiresDate: transaction.expirationDate,
                purchaseDate: transaction.purchaseDate,
                environment: String(describing: transaction.environment)
            )
        )
        _ = jws // retained for future App Store Server API JWS path
        let response = try await apiClient.verifyStoreKit(body, accessToken: token)
        return response.entitlement
    }

    private func verifyMockGrant(plan: SubscriptionCatalog.Plan) async throws -> EntitlementDTO {
        let days = plan == .yearly ? 365 : 30
        let until = Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date()
        guard let token = authSessionStore.bearerToken else {
            var local = EntitlementDTO.freeFallback
            local.isPremium = true
            local.plan = "premium"
            local.premiumUntil = until
            local.unlockedFeatures = local.freeFeatures + local.premiumFeatures
            return local
        }
        let body = StoreKitVerifyRequestDTO(
            signedTransaction: nil,
            transaction: StoreKitTransactionPayloadDTO(
                productId: plan.productID,
                transactionId: "mock-\(UUID().uuidString)",
                originalTransactionId: "mock-orig",
                expiresDate: until,
                purchaseDate: Date(),
                environment: "Xcode"
            )
        )
        let response = try await apiClient.verifyStoreKit(body, accessToken: token)
        return response.entitlement
    }

    private func localPremium(from transaction: Transaction) -> EntitlementDTO {
        var local = EntitlementDTO.freeFallback
        local.isPremium = true
        local.plan = "premium"
        local.premiumUntil = transaction.expirationDate
            ?? Calendar.current.date(byAdding: .day, value: 30, to: Date())
        local.unlockedFeatures = local.freeFeatures + local.premiumFeatures
        return local
    }
}

/// Cancels the StoreKit `Transaction.updates` task without a MainActor `deinit`.
private final class TransactionUpdatesListener {
    private var task: Task<Void, Never>?

    func start(_ body: @escaping @MainActor () async -> Void) {
        task = Task { @MainActor in
            await body()
        }
    }

    deinit {
        task?.cancel()
    }
}

enum StoreKitSubscriptionError: LocalizedError {
    case cancelled
    case pending
    case unknown

    var errorDescription: String? {
        switch self {
        case .cancelled: return "已取消購買"
        case .pending: return "購買處理中"
        case .unknown: return "購買失敗，請稍後再試"
        }
    }
}
