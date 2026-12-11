import XCTest
@testable import NorthStar

/// NS-92 — Onboarding first wow → 今日指引 climax handoff.
@MainActor
final class OnboardingClimaxTests: XCTestCase {

    func testClimaxShowsIdentityAgencyAndPrimaryCTALabels() {
        let content = OnboardingClimaxBuilder.make(
            identitySummary: DualIdentitySummary.productSpecExample,
            dayMaster: "壬水"
        )
        XCTAssertEqual(content.identityZh, "壬水 · 紫微天府")
        XCTAssertFalse(content.agencySentenceZh.isEmpty)
        XCTAssertFalse(content.agencySentenceEn.isEmpty)
        XCTAssertEqual(content.primaryCTAZh, "看今日指引")
        XCTAssertEqual(content.primaryCTAEn, "See today's guidance")
        XCTAssertEqual(content.secondaryCTAZh, "稍後再說")
        XCTAssertEqual(content.secondaryCTAEn, "Maybe later")
        XCTAssertNil(content.honestyChipZh)
        XCTAssertEqual(OnboardingClimaxContent.dailySource, "onboarding_wow")
    }

    /// NS-108 — unknown precision never claims confident 命宮主星.
    func testUnknownPrecisionShowsHonestyChipNotMingGongClaim() {
        let content = OnboardingClimaxBuilder.make(
            identitySummary: "壬水 · 紫微天府",
            dayMaster: "壬水",
            precision: .unknown
        )
        XCTAssertEqual(content.identityZh, "壬水 · 時辰待確認")
        XCTAssertEqual(content.honestyChipZh, BirthTimeHonestyCopy.chipZh)
        XCTAssertEqual(content.softRefineCTAZh, BirthTimeHonestyCopy.softRefineCTAZh)
        XCTAssertTrue(content.showsHonesty)
        XCTAssertFalse(content.identityZh.contains("紫微天府"))
        XCTAssertTrue(BirthTimeHonestyCopy.isCopySafe(content.honestyChipZh ?? ""))
        XCTAssertFalse(BirthTimeHonestyCopy.isCopySafe("不確認會算錯一生"))
    }

    func testAgencyCopyBansFearAndMarketplaceUpsells() {
        let content = OnboardingClimaxBuilder.make(
            identitySummary: "庚金 · 武曲天相",
            dayMaster: "庚金"
        )
        for text in [
            content.agencySentenceZh,
            content.agencySentenceEn,
            content.primaryCTAZh,
            content.secondaryCTAZh,
        ] {
            XCTAssertTrue(
                OnboardingClimaxBuilder.isCopySafe(text),
                "Unsafe climax copy: \(text)"
            )
        }
        for fragment in OnboardingClimaxBuilder.bannedFragments {
            XCTAssertTrue(OnboardingClimaxBuilder.bannedFragments.contains(fragment))
        }
        XCTAssertTrue(OnboardingClimaxBuilder.bannedFragments.contains("大凶"))
        XCTAssertFalse(OnboardingClimaxBuilder.isCopySafe("今日大凶勿出門"))
    }

    func testWuXingHintMapsDayMasterElement() {
        XCTAssertEqual(OnboardingClimaxBuilder.wuXingHint(from: "壬水"), "水")
        XCTAssertEqual(OnboardingClimaxBuilder.wuXingHint(from: "丙火 · 紫微"), "火")
        XCTAssertEqual(OnboardingClimaxBuilder.wuXingHint(from: "unknown"), "平")
    }

    func testOnboardingViewWiresClimaxStepToDailyWithoutPaywallOrFriends() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/OnboardingView.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("OnboardingClimaxView"))
        XCTAssertTrue(source.contains("climaxStep"))
        XCTAssertTrue(source.contains("advanceToClimax"))
        XCTAssertTrue(source.contains("routeToDaily: true"))
        XCTAssertTrue(source.contains("routeToDaily: false"))
        XCTAssertTrue(source.contains("friendsOutcome"))
        XCTAssertTrue(source.contains("navigation.selectedTab = .daily"))
        XCTAssertTrue(source.contains("OnboardingClimaxContent.dailySource"))
        // Never force friends or hard paywall on climax exit.
        let climaxRange = source.range(of: "func finishOnboarding")!
        let after = source[climaxRange.lowerBound...]
        let end = after.range(of: "\n    private func makeDraftProfile")?.lowerBound
            ?? after.endIndex
        let body = String(after[..<end])
        XCTAssertFalse(body.contains("AddFriends"))
        XCTAssertFalse(body.contains("SoftPaywall"))
        XCTAssertFalse(body.contains("requestAuthorization"))
        XCTAssertFalse(body.contains("PaywallView"))
        XCTAssertFalse(body.contains("presentPaywall"))
    }

    func testClimaxViewAccessibilityAndReduceMotionSurface() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/OnboardingClimaxView.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("onboarding.climax.identity"))
        XCTAssertTrue(source.contains("onboarding.climax.primary"))
        XCTAssertTrue(source.contains("reduceMotion"))
        XCTAssertTrue(source.contains("accessibilityLabel"))
        XCTAssertTrue(source.contains("trackOnboardingWowShown"))
        // No OS notification dialog / hard paywall on this screen.
        XCTAssertFalse(source.contains("requestAuthorization"))
        XCTAssertFalse(source.contains("SoftPaywall"))
        XCTAssertFalse(source.contains("StoreKit"))
    }

    func testRevealContinueHandsOffToClimaxNotHome() throws {
        let revealPath = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/DualChartRevealView.swift")
        let reveal = try String(contentsOf: revealPath, encoding: .utf8)
        XCTAssertTrue(reveal.contains("return \"繼續\""))
        XCTAssertFalse(reveal.contains("進入北辰"))

        let onboardingPath = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/OnboardingView.swift")
        let onboarding = try String(contentsOf: onboardingPath, encoding: .utf8)
        // NS-136 — reveal continues into dual-lens; dual-lens continues into climax.
        XCTAssertTrue(onboarding.contains("onContinue: { advanceToDualLens() }"))
        XCTAssertTrue(onboarding.contains("advanceToClimax()"))
        XCTAssertFalse(onboarding.contains("completeAfterReveal"))
    }

    func testAnalyticsEventsExistOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.onboardingWowShown.rawValue, "onboarding_wow_shown")
        XCTAssertEqual(AnalyticsEvent.onboardingToDailyTap.rawValue, "onboarding_to_daily_tap")
        XCTAssertEqual(
            AnalyticsEvent.onboardingWowSkippedSecondary.rawValue,
            "onboarding_wow_skipped_secondary"
        )
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingWowShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingToDailyTap))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingWowSkippedSecondary))
    }
}
