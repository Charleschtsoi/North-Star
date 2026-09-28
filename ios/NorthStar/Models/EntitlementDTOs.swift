import Foundation

/// Freemium entitlement snapshot from `GET /entitlements` (NS-42 / NS-43).
struct EntitlementDTO: Codable, Equatable, Sendable {
    var isPremium: Bool
    var premiumUntil: Date?
    var plan: String
    var monthlyPriceUsd: String
    var monthlyPriceDisplay: String
    var yearlyPriceUsd: String
    var yearlyPriceDisplay: String
    var currency: String
    var freeFeatures: [String]
    var premiumFeatures: [String]
    var unlockedFeatures: [String]
    var freeFriendLimit: Int
    var productMonthly: String?
    var productYearly: String?

    enum CodingKeys: String, CodingKey {
        case isPremium = "is_premium"
        case premiumUntil = "premium_until"
        case plan
        case monthlyPriceUsd = "monthly_price_usd"
        case monthlyPriceDisplay = "monthly_price_display"
        case yearlyPriceUsd = "yearly_price_usd"
        case yearlyPriceDisplay = "yearly_price_display"
        case currency
        case freeFeatures = "free_features"
        case premiumFeatures = "premium_features"
        case unlockedFeatures = "unlocked_features"
        case freeFriendLimit = "free_friend_limit"
        case productMonthly = "product_monthly"
        case productYearly = "product_yearly"
    }

    /// Locked product prices (Product Spec §6 / NS-43 StoreKit SKUs).
    static let lockedMonthlyPriceDisplay = "$7.99/mo"
    static let lockedMonthlyPriceUsd = "7.99"
    static let lockedYearlyPriceDisplay = "$59.99/yr"
    static let lockedYearlyPriceUsd = "59.99"

    static let freeFallback = EntitlementDTO(
        isPremium: false,
        premiumUntil: nil,
        plan: "free",
        monthlyPriceUsd: lockedMonthlyPriceUsd,
        monthlyPriceDisplay: lockedMonthlyPriceDisplay,
        yearlyPriceUsd: lockedYearlyPriceUsd,
        yearlyPriceDisplay: lockedYearlyPriceDisplay,
        currency: "USD",
        freeFeatures: [
            "natal_bazi", "natal_ziwei", "daily_card", "friend_compare_1", "summaries",
        ],
        premiumFeatures: [
            "full_timelines", "unlimited_friends", "deep_ai", "sihua_overlays", "cross_analysis",
            "gonggan_sihua",
        ],
        unlockedFeatures: [
            "natal_bazi", "natal_ziwei", "daily_card", "friend_compare_1", "summaries",
        ],
        freeFriendLimit: 1,
        productMonthly: SubscriptionCatalog.monthlyProductID,
        productYearly: SubscriptionCatalog.yearlyProductID
    )

    func allows(_ feature: String) -> Bool {
        if freeFeatures.contains(feature) { return true }
        return isPremium && premiumFeatures.contains(feature)
    }

    /// Backwards-compatible decode — yearly fields default when older APIs omit them.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        isPremium = try c.decode(Bool.self, forKey: .isPremium)
        premiumUntil = try c.decodeIfPresent(Date.self, forKey: .premiumUntil)
        plan = try c.decode(String.self, forKey: .plan)
        monthlyPriceUsd = try c.decode(String.self, forKey: .monthlyPriceUsd)
        monthlyPriceDisplay = try c.decode(String.self, forKey: .monthlyPriceDisplay)
        yearlyPriceUsd = try c.decodeIfPresent(String.self, forKey: .yearlyPriceUsd)
            ?? Self.lockedYearlyPriceUsd
        yearlyPriceDisplay = try c.decodeIfPresent(String.self, forKey: .yearlyPriceDisplay)
            ?? Self.lockedYearlyPriceDisplay
        currency = try c.decodeIfPresent(String.self, forKey: .currency) ?? "USD"
        freeFeatures = try c.decode([String].self, forKey: .freeFeatures)
        premiumFeatures = try c.decode([String].self, forKey: .premiumFeatures)
        unlockedFeatures = try c.decode([String].self, forKey: .unlockedFeatures)
        freeFriendLimit = try c.decodeIfPresent(Int.self, forKey: .freeFriendLimit) ?? 1
        productMonthly = try c.decodeIfPresent(String.self, forKey: .productMonthly)
        productYearly = try c.decodeIfPresent(String.self, forKey: .productYearly)
    }

    init(
        isPremium: Bool,
        premiumUntil: Date?,
        plan: String,
        monthlyPriceUsd: String,
        monthlyPriceDisplay: String,
        yearlyPriceUsd: String,
        yearlyPriceDisplay: String,
        currency: String,
        freeFeatures: [String],
        premiumFeatures: [String],
        unlockedFeatures: [String],
        freeFriendLimit: Int,
        productMonthly: String? = nil,
        productYearly: String? = nil
    ) {
        self.isPremium = isPremium
        self.premiumUntil = premiumUntil
        self.plan = plan
        self.monthlyPriceUsd = monthlyPriceUsd
        self.monthlyPriceDisplay = monthlyPriceDisplay
        self.yearlyPriceUsd = yearlyPriceUsd
        self.yearlyPriceDisplay = yearlyPriceDisplay
        self.currency = currency
        self.freeFeatures = freeFeatures
        self.premiumFeatures = premiumFeatures
        self.unlockedFeatures = unlockedFeatures
        self.freeFriendLimit = freeFriendLimit
        self.productMonthly = productMonthly
        self.productYearly = productYearly
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(isPremium, forKey: .isPremium)
        try c.encodeIfPresent(premiumUntil, forKey: .premiumUntil)
        try c.encode(plan, forKey: .plan)
        try c.encode(monthlyPriceUsd, forKey: .monthlyPriceUsd)
        try c.encode(monthlyPriceDisplay, forKey: .monthlyPriceDisplay)
        try c.encode(yearlyPriceUsd, forKey: .yearlyPriceUsd)
        try c.encode(yearlyPriceDisplay, forKey: .yearlyPriceDisplay)
        try c.encode(currency, forKey: .currency)
        try c.encode(freeFeatures, forKey: .freeFeatures)
        try c.encode(premiumFeatures, forKey: .premiumFeatures)
        try c.encode(unlockedFeatures, forKey: .unlockedFeatures)
        try c.encode(freeFriendLimit, forKey: .freeFriendLimit)
        try c.encodeIfPresent(productMonthly, forKey: .productMonthly)
        try c.encodeIfPresent(productYearly, forKey: .productYearly)
    }
}

struct EntitlementSyncRequestDTO: Codable, Sendable {
    var premiumUntil: Date?
    var source: String

    enum CodingKeys: String, CodingKey {
        case premiumUntil = "premium_until"
        case source
    }
}

/// `POST /entitlements/verify` body (NS-43).
struct StoreKitVerifyRequestDTO: Codable, Sendable {
    var signedTransaction: String?
    var transaction: StoreKitTransactionPayloadDTO?

    enum CodingKeys: String, CodingKey {
        case signedTransaction = "signed_transaction"
        case transaction
    }
}

struct StoreKitTransactionPayloadDTO: Codable, Sendable {
    var productId: String
    var transactionId: String
    var originalTransactionId: String?
    var expiresDate: Date?
    var purchaseDate: Date?
    var environment: String?

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
        case transactionId = "transactionId"
        case originalTransactionId = "originalTransactionId"
        case expiresDate = "expiresDate"
        case purchaseDate = "purchaseDate"
        case environment
    }
}

struct StoreKitVerifyResponseDTO: Codable, Equatable, Sendable {
    var entitlement: EntitlementDTO
    var productId: String
    var transactionId: String
    var originalTransactionId: String
    var environment: String
    var subscriptionPlan: String

    enum CodingKeys: String, CodingKey {
        case entitlement
        case productId = "product_id"
        case transactionId = "transaction_id"
        case originalTransactionId = "original_transaction_id"
        case environment
        case subscriptionPlan = "subscription_plan"
    }
}

struct EntitlementGateDTO: Codable, Equatable, Sendable {
    var feature: String
    var allowed: Bool
    var isPremium: Bool
    var monthlyPriceDisplay: String

    enum CodingKeys: String, CodingKey {
        case feature
        case allowed
        case isPremium = "is_premium"
        case monthlyPriceDisplay = "monthly_price_display"
    }
}

/// Named premium feature keys shared with the backend matrix.
enum PremiumFeature: String, CaseIterable {
    case fullTimelines = "full_timelines"
    case unlimitedFriends = "unlimited_friends"
    case deepAI = "deep_ai"
    case sihuaOverlays = "sihua_overlays"
    case crossAnalysis = "cross_analysis"
    case gongganSiHua = "gonggan_sihua"

    var titleZh: String {
        switch self {
        case .fullTimelines: return "完整大運／流年"
        case .unlimitedFriends: return "無限合盤好友"
        case .deepAI: return "深度 AI 解讀"
        case .sihuaOverlays: return "四化流限疊加"
        case .crossAnalysis: return "八字 × 紫微對讀"
        case .gongganSiHua: return "宮干四化"
        }
    }
}
