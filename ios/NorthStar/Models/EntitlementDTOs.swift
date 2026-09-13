import Foundation

/// Freemium entitlement snapshot from `GET /entitlements` (NS-42).
struct EntitlementDTO: Codable, Equatable, Sendable {
    var isPremium: Bool
    var premiumUntil: Date?
    var plan: String
    var monthlyPriceUsd: String
    var monthlyPriceDisplay: String
    var currency: String
    var freeFeatures: [String]
    var premiumFeatures: [String]
    var unlockedFeatures: [String]
    var freeFriendLimit: Int

    enum CodingKeys: String, CodingKey {
        case isPremium = "is_premium"
        case premiumUntil = "premium_until"
        case plan
        case monthlyPriceUsd = "monthly_price_usd"
        case monthlyPriceDisplay = "monthly_price_display"
        case currency
        case freeFeatures = "free_features"
        case premiumFeatures = "premium_features"
        case unlockedFeatures = "unlocked_features"
        case freeFriendLimit = "free_friend_limit"
    }

    /// Locked product price until StoreKit (NS-43). Matches backend MONTHLY_PRICE_USD.
    static let lockedMonthlyPriceDisplay = "$7.99/mo"
    static let lockedMonthlyPriceUsd = "7.99"

    static let freeFallback = EntitlementDTO(
        isPremium: false,
        premiumUntil: nil,
        plan: "free",
        monthlyPriceUsd: lockedMonthlyPriceUsd,
        monthlyPriceDisplay: lockedMonthlyPriceDisplay,
        currency: "USD",
        freeFeatures: [
            "natal_bazi", "natal_ziwei", "daily_card", "friend_compare_1", "summaries",
        ],
        premiumFeatures: [
            "full_timelines", "unlimited_friends", "deep_ai", "sihua_overlays", "cross_analysis",
        ],
        unlockedFeatures: [
            "natal_bazi", "natal_ziwei", "daily_card", "friend_compare_1", "summaries",
        ],
        freeFriendLimit: 1
    )

    func allows(_ feature: String) -> Bool {
        if freeFeatures.contains(feature) { return true }
        return isPremium && premiumFeatures.contains(feature)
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

    var titleZh: String {
        switch self {
        case .fullTimelines: return "完整大運／流年"
        case .unlimitedFriends: return "無限合盤好友"
        case .deepAI: return "深度 AI 解讀"
        case .sihuaOverlays: return "四化流限疊加"
        case .crossAnalysis: return "八字 × 紫微對讀"
        }
    }
}
