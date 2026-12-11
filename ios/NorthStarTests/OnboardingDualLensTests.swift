import XCTest
@testable import NorthStar

/// NS-136 — Onboarding dual-core first-wow 「兩種視角」 beat.
@MainActor
final class OnboardingDualLensTests: XCTestCase {

    func testDualLensCopyJobsAndPrimaryCTA() {
        let content = OnboardingDualLensBuilder.make(
            identitySummary: DualIdentitySummary.productSpecExample
        )
        XCTAssertEqual(content.identityZh, "壬水 · 紫微天府")
        XCTAssertEqual(content.eyebrowZh, "兩種視角")
        XCTAssertEqual(content.baziJobZh, "八字 · 時間節奏")
        XCTAssertEqual(content.baziJobEn, "八字 — the rhythm of time")
        XCTAssertEqual(content.ziweiJobZh, "紫微 · 人生領域")
        XCTAssertEqual(content.ziweiJobEn, "紫微 — the domains of a life")
        XCTAssertEqual(content.peekBaziZh, "先看八字")
        XCTAssertEqual(content.peekZiweiZh, "先看紫微")
        XCTAssertEqual(content.primaryCTAZh, "看看今日指引")
        XCTAssertEqual(content.primaryCTAEn, "See today's guidance")
        // One breath — no full 十二宮 / 十神 dump in beat copy.
        XCTAssertFalse(content.titleZh.contains("十二宮"))
        XCTAssertFalse(content.baziJobZh.contains("十神"))
        XCTAssertFalse(content.ziweiJobZh.contains("十二宮"))
    }

    func testCopyBansFearMarketplaceAndMustLearnPressure() {
        let content = OnboardingDualLensBuilder.make(identitySummary: "庚金 · 武曲天相")
        for text in [
            content.titleZh, content.baziJobZh, content.ziweiJobZh,
            content.primaryCTAZh, content.peekBaziZh, content.peekZiweiZh,
        ] {
            XCTAssertTrue(
                OnboardingDualLensBuilder.isCopySafe(text),
                "Unsafe dual-lens copy: \(text)"
            )
        }
        XCTAssertTrue(OnboardingDualLensBuilder.bannedFragments.contains("大吉大利"))
        XCTAssertTrue(OnboardingDualLensBuilder.bannedFragments.contains("必須學會"))
        XCTAssertFalse(OnboardingDualLensBuilder.isCopySafe("你必須學會雙盤才算完整"))
        XCTAssertFalse(OnboardingDualLensBuilder.isCopySafe("今日大吉大利"))
    }

    func testPeekGlanceStaysFiniteNotFullGlossary() {
        XCTAssertTrue(OnboardingDualLensBuilder.peekIsGlanceOnly(pillarCount: 4, palacePreviewCount: 1))
        XCTAssertFalse(OnboardingDualLensBuilder.peekIsGlanceOnly(pillarCount: 5, palacePreviewCount: 1))
        XCTAssertFalse(OnboardingDualLensBuilder.peekIsGlanceOnly(pillarCount: 4, palacePreviewCount: 12))
    }

    func testOnboardingViewInsertsBeatBeforeClimax() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/OnboardingView.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("OnboardingDualLensView"))
        XCTAssertTrue(source.contains("dualLensStep"))
        XCTAssertTrue(source.contains("advanceToDualLens"))
        XCTAssertTrue(source.contains("onContinue: { advanceToDualLens() }"))
        XCTAssertTrue(source.contains("trackOnboardingDualLensContinued"))
        XCTAssertTrue(source.contains("trackOnboardingDualLensPeekBazi"))
        XCTAssertTrue(source.contains("trackOnboardingDualLensPeekZwds"))
        XCTAssertTrue(source.contains("advanceToClimax()"))
        // Beat never owns OS / Apple / friends / paywall.
        let dualRange = source.range(of: "else if step == dualLensStep")!
        let after = source[dualRange.lowerBound...]
        let end = after.range(of: "else if step == climaxStep")?.lowerBound ?? after.endIndex
        let body = String(after[..<end])
        XCTAssertFalse(body.contains("requestAuthorization"))
        XCTAssertFalse(body.contains("SoftPaywall"))
        XCTAssertFalse(body.contains("SignInWithApple"))
        XCTAssertFalse(body.contains("AddFriends"))
        XCTAssertFalse(body.contains("UNUserNotificationCenter"))
    }

    func testDualLensViewAccessibilityAndReduceMotion() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/OnboardingDualLensView.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("onboarding.dualLens.bazi"))
        XCTAssertTrue(source.contains("onboarding.dualLens.ziwei"))
        XCTAssertTrue(source.contains("onboarding.dualLens.primary"))
        XCTAssertTrue(source.contains("onboarding.dualLens.peek.bazi"))
        XCTAssertTrue(source.contains("onboarding.dualLens.peek.ziwei"))
        XCTAssertTrue(source.contains("reduceMotion"))
        XCTAssertTrue(source.contains("accessibilityLabel"))
        XCTAssertTrue(source.contains("trackOnboardingDualLensShown"))
        XCTAssertFalse(source.contains("requestAuthorization"))
        XCTAssertFalse(source.contains("SoftPaywall"))
        XCTAssertFalse(source.contains("StoreKit"))
        // Peek glance stays finite.
        XCTAssertTrue(source.contains("pillars.prefix(4)"))
        XCTAssertTrue(source.contains("radialPalaceOrder.first"))
    }

    func testAnalyticsEventsExistOutsideCoreFunnel() {
        XCTAssertEqual(
            AnalyticsEvent.onboardingDualLensShown.rawValue,
            "onboarding_dual_lens_shown"
        )
        XCTAssertEqual(
            AnalyticsEvent.onboardingDualLensPeekBazi.rawValue,
            "onboarding_dual_lens_peek_bazi"
        )
        XCTAssertEqual(
            AnalyticsEvent.onboardingDualLensPeekZwds.rawValue,
            "onboarding_dual_lens_peek_zwds"
        )
        XCTAssertEqual(
            AnalyticsEvent.onboardingDualLensContinued.rawValue,
            "onboarding_dual_lens_continued"
        )
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingDualLensShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingDualLensPeekBazi))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingDualLensPeekZwds))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingDualLensContinued))
    }

    func testTrackHelpersFireDistinctEvents() {
        let memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defer { AnalyticsService.install(NoOpAnalyticsClient()) }

        AnalyticsService.shared.trackOnboardingDualLensShown()
        AnalyticsService.shared.trackOnboardingDualLensPeekBazi()
        AnalyticsService.shared.trackOnboardingDualLensPeekZwds()
        AnalyticsService.shared.trackOnboardingDualLensContinued()

        XCTAssertEqual(memory.count(of: .onboardingDualLensShown), 1)
        XCTAssertEqual(memory.count(of: .onboardingDualLensPeekBazi), 1)
        XCTAssertEqual(memory.count(of: .onboardingDualLensPeekZwds), 1)
        XCTAssertEqual(memory.count(of: .onboardingDualLensContinued), 1)
        XCTAssertEqual(memory.events[0].properties["surface"], "onboarding_dual_lens")
        XCTAssertEqual(memory.events[1].properties["peek"], "bazi")
        XCTAssertEqual(memory.events[2].properties["peek"], "zwds")
        XCTAssertEqual(memory.events[3].properties["destination"], "onboarding_climax")
    }
}
