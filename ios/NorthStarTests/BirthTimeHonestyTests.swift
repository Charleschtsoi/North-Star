import XCTest
@testable import NorthStar

/// NS-108 — 「時辰不確定」 honesty path (no silent fake precision).
@MainActor
final class BirthTimeHonestyTests: XCTestCase {

    func testThreeWayPrecisionAndUnknownSetsRawValue() {
        XCTAssertEqual(BirthTimePrecisionKind.unknown.rawValue, "unknown")
        XCTAssertEqual(BirthTimePrecisionKind.unknown.detailLabelZh, "時辰不詳 / 不確定")
        XCTAssertTrue(BirthTimeHonestyPolicy.requiresHonesty(.unknown))
        XCTAssertFalse(BirthTimeHonestyPolicy.requiresHonesty(.shichen))
        XCTAssertFalse(BirthTimeHonestyPolicy.requiresHonesty(.exact))
    }

    func testEnginePlaceholderNeverPresentedAsChosenTime() {
        let zi = Shichen.all[0]
        let clock = BirthTimeHonestyPolicy.engineClock(
            precision: .unknown,
            exactHour: 7,
            exactMinute: 30,
            shichen: zi
        )
        XCTAssertEqual(clock.hour, BirthTimeHonestyPolicy.enginePlaceholderHour)
        XCTAssertEqual(clock.minute, BirthTimeHonestyPolicy.enginePlaceholderMinute)
        XCTAssertEqual(BirthTimeHonestyPolicy.unknownTimeLabelZh, "不詳")
        // UI label must not equal a mid-時辰 presentation of the sentinel.
        XCTAssertNotEqual(BirthTimeHonestyPolicy.unknownTimeLabelZh, "午時")
        XCTAssertFalse(BirthTimeHonestyPolicy.unknownTimeLabelZh.contains("12"))
    }

    func testSkipDingpanWhenUnknown() {
        XCTAssertTrue(BirthTimeHonestyPolicy.shouldSkipOnboardingDingpan(.unknown))
        XCTAssertFalse(BirthTimeHonestyPolicy.shouldSkipOnboardingDingpan(.shichen))
    }

    func testConfidenceBannerOnlyForUnknown() {
        XCTAssertNil(BirthTimeConfidenceBannerModel.from(precisionRaw: "shichen"))
        XCTAssertNil(BirthTimeConfidenceBannerModel.from(precisionRaw: "exact"))
        let banner = BirthTimeConfidenceBannerModel.from(precisionRaw: "unknown", showsRefineCTA: true)
        XCTAssertEqual(banner?.noteZh, BirthTimeHonestyCopy.confidenceNoteZh)
        XCTAssertEqual(banner?.softRefineCTAZh, BirthTimeHonestyCopy.softRefineCTAZh)
        XCTAssertTrue(BirthTimeHonestyCopy.isCopySafe(banner?.noteZh ?? ""))
    }

    func testDualIdentitySuppressesMingGongWhenUnknown() {
        let profile = LocalUserProfile(
            gender: "female",
            birthYear: 1990,
            birthMonth: 5,
            birthDay: 15,
            birthHour: BirthTimeHonestyPolicy.enginePlaceholderHour,
            birthMinute: 0,
            birthTimePrecision: BirthTimePrecisionKind.unknown.rawValue
        )
        let natal = NatalBaZiCaster.cast(from: profile)
        XCTAssertNotNil(natal)
        let identity = DualIdentitySummary.resolve(chart: nil, natal: natal, profile: profile)
        XCTAssertEqual(identity?.hasMingGongStars, false)
        XCTAssertEqual(identity?.mingGongStars, [])
        XCTAssertTrue(identity?.summary.contains("時辰待確認") == true)
        XCTAssertFalse(identity?.summary.contains("紫微") == true)
    }

    func testAnalyticsEventsOutsideCoreFunnel() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Analytics/AnalyticsEvent.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("onboarding_time_precision_unknown"))
        XCTAssertTrue(source.contains("onboarding_unknown_to_daily"))
        XCTAssertTrue(source.contains("onboarding_dingpan_invite_tap"))
        // Must stay outside coreFunnel list.
        let funnelRange = source.range(of: "static let coreFunnel")!
        let after = source[funnelRange.lowerBound...]
        let end = after.range(of: "\n    var titleZh")?.lowerBound ?? after.endIndex
        let funnelBody = String(after[..<end])
        XCTAssertFalse(funnelBody.contains("onboardingTimePrecisionUnknown"))
        XCTAssertFalse(funnelBody.contains("onboardingUnknownToDaily"))
        XCTAssertFalse(funnelBody.contains("onboardingDingpanInviteTap"))
    }

    func testOnboardingViewWiresUnknownPathAndSoftRefine() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/OnboardingView.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("timePrecision"))
        XCTAssertTrue(source.contains("onboarding.timePrecision"))
        XCTAssertTrue(source.contains("shouldSkipOnboardingDingpan"))
        XCTAssertTrue(source.contains("trackOnboardingTimePrecisionUnknown"))
        XCTAssertTrue(source.contains("trackOnboardingUnknownToDaily"))
        XCTAssertTrue(source.contains("routeToProfileDingpan"))
        XCTAssertTrue(source.contains("selectedTab = .profile"))
        // No FOMO / marketplace gate.
        XCTAssertFalse(source.contains("不確認會算錯一生"))
        XCTAssertFalse(source.contains("PaywallView"))
    }

    func testClimaxViewAnnouncesHonestyChipForVoiceOver() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/OnboardingClimaxView.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("onboarding.climax.honestyChip"))
        XCTAssertTrue(source.contains("accessibilityLabel(chipZh)"))
        XCTAssertTrue(source.contains("onboarding.climax.softRefine"))
    }

    func testDailyAndChartSurfacesShowConfidenceBanner() throws {
        let daily = try String(
            contentsOf: URL(fileURLWithPath: #file)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("NorthStar/Views/DailyHomeView.swift"),
            encoding: .utf8
        )
        let chart = try String(
            contentsOf: URL(fileURLWithPath: #file)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("NorthStar/Views/ChartHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(daily.contains("BirthTimeConfidenceBanner"))
        XCTAssertTrue(daily.contains("daily.birthTime.confidence"))
        XCTAssertTrue(chart.contains("BirthTimeConfidenceBanner"))
        XCTAssertTrue(chart.contains("chart.birthTime.confidence"))
    }
}
