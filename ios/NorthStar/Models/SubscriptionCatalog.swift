import Foundation

/// StoreKit 2 product catalog for 星命版 Premium (NS-43).
///
/// Locked list prices match Product Spec §6:
/// - Monthly ``app.beichen.premium.monthly`` → USD $7.99
/// - Yearly  ``app.beichen.premium.yearly``  → USD $59.99
///
/// TW / HK / SG storefronts use App Store–localized `Product.displayPrice`
/// when available; ``localizedFallback`` documents regional anchors for
/// offline / pre-load paywall copy.
enum SubscriptionCatalog {
    static let monthlyProductID = "app.beichen.premium.monthly"
    static let yearlyProductID = "app.beichen.premium.yearly"

    static let allProductIDs: Set<String> = [monthlyProductID, yearlyProductID]

    static let lockedMonthlyUSD = "7.99"
    static let lockedYearlyUSD = "59.99"
    static let lockedMonthlyDisplay = "$7.99/mo"
    static let lockedYearlyDisplay = "$59.99/yr"

    enum Plan: String, CaseIterable, Identifiable {
        case monthly
        case yearly

        var id: String { rawValue }

        var productID: String {
            switch self {
            case .monthly: return SubscriptionCatalog.monthlyProductID
            case .yearly: return SubscriptionCatalog.yearlyProductID
            }
        }

        var lockedUSD: String {
            switch self {
            case .monthly: return SubscriptionCatalog.lockedMonthlyUSD
            case .yearly: return SubscriptionCatalog.lockedYearlyUSD
            }
        }

        var lockedDisplay: String {
            switch self {
            case .monthly: return SubscriptionCatalog.lockedMonthlyDisplay
            case .yearly: return SubscriptionCatalog.lockedYearlyDisplay
            }
        }

        var titleZh: String {
            switch self {
            case .monthly: return "每月"
            case .yearly: return "每年"
            }
        }
    }

    /// Regional fallback display strings (繁中 / EN mix matching App Store style).
    static let localizedFallback: [String: [Plan: String]] = [
        "US": [.monthly: "$7.99/mo", .yearly: "$59.99/yr"],
        "TW": [.monthly: "NT$250/月", .yearly: "NT$1,890/年"],
        "HK": [.monthly: "HK$68/月", .yearly: "HK$488/年"],
        "SG": [.monthly: "S$10.98/mo", .yearly: "S$78.98/yr"],
    ]

    /// Resolve paywall price copy for a storefront code (e.g. TW, HK, SG, US).
    static func fallbackDisplay(plan: Plan, storefront: String) -> String {
        let key = storefront.uppercased()
        if let map = localizedFallback[key], let value = map[plan] {
            return value
        }
        return plan.lockedDisplay
    }
}
