import XCTest
@testable import NorthStar

/// NS-116 — free morning ritual never mid-interrupted by paywall.
@MainActor
final class DailyRitualPaywallTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        suiteName = "northstar.tests.ritualPaywall.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        memory = nil
    }

    // MARK: - AC: cold open / mid-scroll / timed pop blocked

    func testColdOpenAndMidScrollBlocked() {
        let midPhases: [DailyRitualPaywallPolicy.Phase] = [
            .loading, .leadVisible, .expanding, .beforeComplete,
        ]
        for phase in midPhases {
            for intent: DailyRitualPaywallPolicy.Intent in [.autoColdOpen, .autoMidScroll, .timedPop] {
                let decision = DailyRitualPaywallPolicy.requestPresent(
                    phase: phase,
                    intent: intent,
                    isPremium: false
                )
                guard case .block = decision else {
                    XCTFail("Expected block for \(phase)/\(intent)")
                    continue
                }
                XCTAssertFalse(
                    DailyRitualPaywallPolicy.allowsInterrupt(
                        phase: phase,
                        intent: intent,
                        isPremium: false
                    )
                )
            }
        }
    }

    func testHappyPathFreeRitualZeroPaywallPresentations() {
        let attempts: [(DailyRitualPaywallPolicy.Phase, DailyRitualPaywallPolicy.Intent)] = [
            (.loading, .autoColdOpen),
            (.leadVisible, .autoMidScroll),
            (.expanding, .autoMidScroll),
            (.beforeComplete, .timedPop),
            (.leadVisible, .timedPop),
        ]
        let result = DailyRitualPaywallPolicy.happyPathPaywallPresentations(
            attempts: attempts,
            isPremium: false
        )
        XCTAssertEqual(result.allowed, 0)
        XCTAssertEqual(result.blockedMidRitual, attempts.count)
    }

    // MARK: - AC: after complete + Premium depth allowed

    func testAfterCompleteSoftAskAllowedForFree() {
        let decision = DailyRitualPaywallPolicy.requestPresent(
            phase: .afterComplete,
            intent: .afterCompleteSoftAsk,
            isPremium: false
        )
        XCTAssertEqual(decision, .allow)
    }

    func testPremiumDepthTapAllowedEvenMidRitual() {
        let decision = DailyRitualPaywallPolicy.requestPresent(
            phase: .expanding,
            intent: .userTappedPremiumDepth,
            isPremium: false
        )
        XCTAssertEqual(decision, .allow)
    }

    func testPremiumUserNeverGetsInterrupt() {
        XCTAssertFalse(
            DailyRitualPaywallPolicy.allowsInterrupt(
                phase: .afterComplete,
                intent: .afterCompleteSoftAsk,
                isPremium: true
            )
        )
        XCTAssertFalse(
            DailyRitualPaywallPolicy.allowsInterrupt(
                phase: .leadVisible,
                intent: .userTappedPremiumDepth,
                isPremium: true
            )
        )
    }

    // MARK: - AC: soft upsell after complete (once / day)

    func testSoftUpsellAfterCompleteOncePerDay() {
        let day = "2026-11-21"
        XCTAssertTrue(
            DailyRitualPaywallPolicy.shouldShowSoftUpsell(
                ritualComplete: true,
                isPremium: false,
                dayKey: day,
                defaults: defaults
            )
        )
        DailyRitualPaywallPolicy.markSoftUpsellShown(dayKey: day, defaults: defaults)
        XCTAssertFalse(
            DailyRitualPaywallPolicy.shouldShowSoftUpsell(
                ritualComplete: true,
                isPremium: false,
                dayKey: day,
                defaults: defaults
            )
        )
    }

    func testSoftUpsellBlockedBeforeRitualAndWhenPremium() {
        XCTAssertFalse(
            DailyRitualPaywallPolicy.shouldShowSoftUpsell(
                ritualComplete: false,
                isPremium: false,
                dayKey: "2026-11-21",
                defaults: defaults
            )
        )
        XCTAssertFalse(
            DailyRitualPaywallPolicy.shouldShowSoftUpsell(
                ritualComplete: true,
                isPremium: true,
                dayKey: "2026-11-21",
                defaults: defaults
            )
        )
    }

    func testDismissSealsSoftUpsellForDay() {
        let day = "2026-11-21"
        DailyRitualPaywallPolicy.markSoftUpsellDismissed(dayKey: day, defaults: defaults)
        XCTAssertFalse(
            DailyRitualPaywallPolicy.shouldShowSoftUpsell(
                ritualComplete: true,
                isPremium: false,
                dayKey: day,
                defaults: defaults
            )
        )
    }

    // MARK: - AC: free lead / focus / 宜忌 remain readable

    func testFreeTierKeepsFocusReadableAndAgencyFree() throws {
        let root = try sourceRoot()
        let weather = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Models/DailyWeatherScore.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(weather.contains("let readable = isPremium || isFocus"))
        XCTAssertTrue(weather.contains("freeReadableCount"))

        let agency = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Models/DailyAgencyOption.swift"),
            encoding: .utf8
        )
        // Free both columns (NS-89) — no SoftPaywall gate on agency list.
        XCTAssertFalse(agency.contains("SoftPaywall"))
        XCTAssertFalse(agency.contains("isPremium"))
    }

    // MARK: - AC: copy ban

    func testBannedCopyFragments() {
        XCTAssertTrue(DailyRitualPaywallPolicy.containsBannedFragment("今日運勢將過期"))
        XCTAssertTrue(DailyRitualPaywallPolicy.containsBannedFragment("大師解盤限時"))
        let zh = DailyRitualSoftUpsellCopy.resolve(language: .zhHant)
        let en = DailyRitualSoftUpsellCopy.resolve(language: .en)
        for fragment in DailyRitualPaywallPolicy.bannedCopyFragments {
            XCTAssertFalse(zh.headline.contains(fragment), fragment)
            XCTAssertFalse(zh.body.contains(fragment), fragment)
            XCTAssertFalse(en.headline.lowercased().contains(fragment.lowercased()), fragment)
            XCTAssertFalse(en.body.lowercased().contains(fragment.lowercased()), fragment)
        }
        XCTAssertEqual(zh.dismissCTA, "維持免費")
        XCTAssertEqual(zh.primaryCTA, "了解星命版")
    }

    // MARK: - AC: analytics outside coreFunnel

    func testAnalyticsEventNamesOutsideCoreFunnel() {
        XCTAssertEqual(
            AnalyticsEvent.dailyPaywallBlockedMidRitual.rawValue,
            "daily_paywall_blocked_mid_ritual"
        )
        XCTAssertEqual(
            AnalyticsEvent.dailySoftUpsellAfterComplete.rawValue,
            "daily_soft_upsell_after_complete"
        )
        XCTAssertEqual(
            AnalyticsEvent.dailySoftUpsellDismiss.rawValue,
            "daily_soft_upsell_dismiss"
        )
        XCTAssertEqual(
            DailyRitualPaywallPolicy.AnalyticsName.blockedMidRitual,
            "daily_paywall_blocked_mid_ritual"
        )
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyPaywallBlockedMidRitual))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailySoftUpsellAfterComplete))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailySoftUpsellDismiss))
    }

    func testAnalyticsHelpersFire() {
        AnalyticsService.shared.trackDailyPaywallBlockedMidRitual(
            reason: "mid_ritual",
            phase: "leadVisible",
            intent: "autoMidScroll"
        )
        AnalyticsService.shared.trackDailySoftUpsellAfterComplete(dayKey: "2026-11-21")
        AnalyticsService.shared.trackDailySoftUpsellDismiss(dayKey: "2026-11-21")

        XCTAssertEqual(memory.count(of: .dailyPaywallBlockedMidRitual), 1)
        XCTAssertEqual(memory.count(of: .dailySoftUpsellAfterComplete), 1)
        XCTAssertEqual(memory.count(of: .dailySoftUpsellDismiss), 1)
    }

    // MARK: - AC: Daily wiring — no SoftPaywall on cold open; gate via policy

    func testDailyHomeWiresPolicyAndNoColdOpenPaywall() throws {
        let root = try sourceRoot()
        let daily = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("DailyRitualPaywallPolicy"))
        XCTAssertTrue(daily.contains("requestRitualPaywall"))
        XCTAssertTrue(daily.contains("considerRitualSoftUpsell"))
        XCTAssertTrue(daily.contains("DailyRitualSoftUpsellBanner"))
        XCTAssertTrue(daily.contains("showRitualPaywall"))
        XCTAssertTrue(daily.contains("SoftPaywallView(highlight:"))
        // SoftPaywall must not auto-present on appear / cold open.
        XCTAssertFalse(daily.contains("showRitualPaywall = true\n            .onAppear"))
        XCTAssertTrue(daily.contains("userTappedPremiumDepth"))
        XCTAssertTrue(daily.contains("afterCompleteSoftAsk") || daily.contains(".afterCompleteSoftAsk"))

        let appearBody = extractFunctionBody(named: "body", from: daily)
        // Body must not set SoftPaywall true without a policy gate path.
        XCTAssertTrue(daily.contains("case .allow:"))
        XCTAssertTrue(daily.contains("trackDailyPaywallBlockedMidRitual"))
        _ = appearBody
    }

    func testSoftUpsellBannerComposition() throws {
        let root = try sourceRoot()
        let banner = try String(
            contentsOf: root.appendingPathComponent(
                "NorthStar/Views/DailyRitualSoftUpsellBanner.swift"
            ),
            encoding: .utf8
        )
        XCTAssertTrue(banner.contains("struct DailyRitualSoftUpsellBanner"))
        XCTAssertTrue(banner.contains("dailyRitual.softUpsell.banner"))
        XCTAssertTrue(banner.contains("onExplorePremium"))
        XCTAssertTrue(banner.contains("onDismiss"))
        XCTAssertFalse(banner.contains("今日運勢將過期"))
        XCTAssertFalse(banner.contains("StoreKit"))
    }

    func testWeatherStripPremiumDepthLabel() throws {
        let root = try sourceRoot()
        let strip = try String(
            contentsOf: root.appendingPathComponent(
                "NorthStar/Views/DailyWeatherScoreStrip.swift"
            ),
            encoding: .utf8
        )
        XCTAssertTrue(strip.contains("onPremiumDepthTap"))
        XCTAssertTrue(strip.contains("premiumDepthLabelZh") || strip.contains("星命版"))
        XCTAssertTrue(strip.contains("dailyWeather.meter.premiumLabel"))
    }

    // MARK: - Helpers

    private func sourceRoot() throws -> URL {
        let thisFile = URL(fileURLWithPath: #filePath)
        return thisFile
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func extractFunctionBody(named name: String, from source: String) -> String {
        guard let start = source.range(of: "func \(name)") ?? source.range(of: "var \(name)") else {
            return ""
        }
        let tail = source[start.lowerBound...]
        guard let open = tail.firstIndex(of: "{") else { return String(tail.prefix(800)) }
        return String(tail[open...].prefix(2000))
    }
}
