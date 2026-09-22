import XCTest
@testable import NorthStar

/// NS-42 — Freemium entitlements + $7.99/mo soft paywall.
final class EntitlementTests: XCTestCase {

    func testLockedPriceIsSevenNinetyNine() {
        XCTAssertEqual(EntitlementDTO.lockedMonthlyPriceUsd, "7.99")
        XCTAssertTrue(EntitlementDTO.lockedMonthlyPriceDisplay.contains("7.99"))
        XCTAssertEqual(EntitlementDTO.freeFallback.monthlyPriceDisplay, "$7.99/mo")
        XCTAssertEqual(EntitlementDTO.lockedYearlyPriceUsd, "59.99")
        XCTAssertEqual(EntitlementDTO.freeFallback.yearlyPriceDisplay, "$59.99/yr")
    }

    func testFreeFallbackKeepsDualNatalAndOneFriend() {
        let free = EntitlementDTO.freeFallback
        XCTAssertFalse(free.isPremium)
        XCTAssertEqual(free.plan, "free")
        XCTAssertEqual(free.freeFriendLimit, 1)
        XCTAssertTrue(free.allows("natal_bazi"))
        XCTAssertTrue(free.allows("natal_ziwei"))
        XCTAssertTrue(free.allows("daily_card"))
        XCTAssertTrue(free.allows("friend_compare_1"))
        XCTAssertTrue(free.allows("summaries"))
        XCTAssertFalse(free.allows("full_timelines"))
        XCTAssertFalse(free.allows("unlimited_friends"))
        XCTAssertFalse(free.allows("deep_ai"))
        XCTAssertFalse(free.allows("sihua_overlays"))
        XCTAssertFalse(free.allows("cross_analysis"))
    }

    func testPremiumUnlocksGatedFeatures() {
        var premium = EntitlementDTO.freeFallback
        premium.isPremium = true
        premium.plan = "premium"
        premium.unlockedFeatures = premium.freeFeatures + premium.premiumFeatures
        XCTAssertTrue(premium.allows("full_timelines"))
        XCTAssertTrue(premium.allows("unlimited_friends"))
        XCTAssertTrue(premium.allows("deep_ai"))
        XCTAssertTrue(premium.allows("sihua_overlays"))
        XCTAssertTrue(premium.allows("cross_analysis"))
        // Natal remains available when premium.
        XCTAssertTrue(premium.allows("natal_bazi"))
        XCTAssertTrue(premium.allows("natal_ziwei"))
    }

    func testDTODecodingPremiumUntil() throws {
        let json = """
        {
          "is_premium": true,
          "premium_until": "2026-12-01T00:00:00Z",
          "plan": "premium",
          "monthly_price_usd": "7.99",
          "monthly_price_display": "$7.99/mo",
          "currency": "USD",
          "free_features": ["natal_bazi"],
          "premium_features": ["full_timelines"],
          "unlocked_features": ["natal_bazi", "full_timelines"],
          "free_friend_limit": 1
        }
        """.data(using: .utf8)!
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let dto = try decoder.decode(EntitlementDTO.self, from: json)
        XCTAssertTrue(dto.isPremium)
        XCTAssertNotNil(dto.premiumUntil)
        XCTAssertEqual(dto.monthlyPriceUsd, "7.99")
        XCTAssertEqual(dto.monthlyPriceDisplay, "$7.99/mo")
    }

    func testSoftPaywallSourceMentionsPrice() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/SoftPaywallView.swift")
        let source = try String(contentsOf: root, encoding: .utf8)
        XCTAssertTrue(source.contains("SoftPaywallView"))
        XCTAssertTrue(source.contains("7.99"))
        XCTAssertTrue(source.contains("本命盤"))
    }

    func testPremiumFeatureTitlesAreTraditionalChinese() {
        XCTAssertEqual(PremiumFeature.fullTimelines.titleZh, "完整大運／流年")
        XCTAssertEqual(PremiumFeature.unlimitedFriends.titleZh, "無限合盤好友")
        XCTAssertEqual(PremiumFeature.deepAI.titleZh, "深度 AI 解讀")
        XCTAssertEqual(PremiumFeature.sihuaOverlays.titleZh, "四化流限疊加")
        XCTAssertEqual(PremiumFeature.crossAnalysis.titleZh, "八字 × 紫微對讀")
    }
}
