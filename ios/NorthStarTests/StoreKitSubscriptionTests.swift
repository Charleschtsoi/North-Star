import XCTest
@testable import NorthStar

/// NS-43 — StoreKit 2 subscription SKUs, restore, TW/HK/SG pricing, 水墨 paywall.
final class StoreKitSubscriptionTests: XCTestCase {

    func testLockedMonthlyAndYearlyPrices() {
        XCTAssertEqual(SubscriptionCatalog.lockedMonthlyUSD, "7.99")
        XCTAssertEqual(SubscriptionCatalog.lockedYearlyUSD, "59.99")
        XCTAssertEqual(SubscriptionCatalog.monthlyProductID, "app.beichen.premium.monthly")
        XCTAssertEqual(SubscriptionCatalog.yearlyProductID, "app.beichen.premium.yearly")
        XCTAssertEqual(EntitlementDTO.lockedYearlyPriceDisplay, "$59.99/yr")
    }

    func testLocalizedFallbackForTWHKSG() {
        XCTAssertTrue(SubscriptionCatalog.fallbackDisplay(plan: .monthly, storefront: "TW").contains("NT$"))
        XCTAssertTrue(SubscriptionCatalog.fallbackDisplay(plan: .yearly, storefront: "TW").contains("年"))
        XCTAssertTrue(SubscriptionCatalog.fallbackDisplay(plan: .monthly, storefront: "HK").contains("HK$"))
        XCTAssertTrue(SubscriptionCatalog.fallbackDisplay(plan: .monthly, storefront: "SG").contains("S$"))
        XCTAssertEqual(
            SubscriptionCatalog.fallbackDisplay(plan: .monthly, storefront: "US"),
            "$7.99/mo"
        )
    }

    func testPaywallSourceHasRestoreAndInkWash() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/SoftPaywallView.swift")
        let source = try String(contentsOf: root, encoding: .utf8)
        XCTAssertTrue(source.contains("InkWashBackground"))
        XCTAssertTrue(source.contains("northStarGold") || source.contains("NorthStarGold"))
        XCTAssertTrue(source.contains("恢復購買"))
        XCTAssertTrue(source.contains("restorePurchases") || source.contains("purchase("))
        XCTAssertTrue(source.contains("yearly") || source.contains("每年"))
    }

    func testStoreKitManagerMentionsVerifyAndRestore() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Services/StoreKitSubscriptionManager.swift")
        let source = try String(contentsOf: root, encoding: .utf8)
        XCTAssertTrue(source.contains("import StoreKit"))
        XCTAssertTrue(source.contains("restorePurchases"))
        XCTAssertTrue(source.contains("verifyStoreKit") || source.contains("entitlements/verify"))
        XCTAssertTrue(source.contains("AppStore.sync"))
    }

    func testDTODecodingIncludesYearlyPrice() throws {
        let json = """
        {
          "is_premium": true,
          "premium_until": "2026-12-01T00:00:00Z",
          "plan": "premium",
          "monthly_price_usd": "7.99",
          "monthly_price_display": "$7.99/mo",
          "yearly_price_usd": "59.99",
          "yearly_price_display": "$59.99/yr",
          "currency": "USD",
          "free_features": ["natal_bazi"],
          "premium_features": ["full_timelines"],
          "unlocked_features": ["natal_bazi", "full_timelines"],
          "free_friend_limit": 1,
          "product_monthly": "app.beichen.premium.monthly",
          "product_yearly": "app.beichen.premium.yearly"
        }
        """.data(using: .utf8)!
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let dto = try decoder.decode(EntitlementDTO.self, from: json)
        XCTAssertEqual(dto.yearlyPriceUsd, "59.99")
        XCTAssertEqual(dto.productYearly, SubscriptionCatalog.yearlyProductID)
    }

    func testStorekitConfigContainsBothSkus() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Config/NorthStar.storekit")
        let source = try String(contentsOf: root, encoding: .utf8)
        XCTAssertTrue(source.contains("app.beichen.premium.monthly"))
        XCTAssertTrue(source.contains("app.beichen.premium.yearly"))
        XCTAssertTrue(source.contains("7.99"))
        XCTAssertTrue(source.contains("59.99"))
    }
}
