import XCTest
@testable import NorthStar

/// NS-150 — Onboarding 「排盤中」 dual-engine anticipation wait.
@MainActor
final class OnboardingChartBuildingTests: XCTestCase {

    func testMaxFourBeatsModernPhilosophicalCopy() {
        XCTAssertEqual(OnboardingChartBuilding.maxBeats, 4)
        XCTAssertEqual(OnboardingChartBuilding.beats.count, 4)
        XCTAssertEqual(OnboardingChartBuilding.beats[0].zh, "對齊節氣與四柱")
        XCTAssertEqual(OnboardingChartBuilding.beats[1].zh, "安頓命宮與主星")
        XCTAssertEqual(OnboardingChartBuilding.beats[2].zh, "收斂成今日可讀的一句")
        XCTAssertFalse(OnboardingChartBuilding.beats[0].en.isEmpty)
        XCTAssertEqual(OnboardingChartBuilding.titleZh, "排盤中")
        XCTAssertEqual(OnboardingChartBuilding.ambientZh, "還在為你排盤")
        for text in OnboardingChartBuilding.allSurfaceCopyZh {
            XCTAssertTrue(
                OnboardingChartBuilding.isCopySafe(text),
                "Unsafe chart-building copy: \(text)"
            )
        }
    }

    func testCopyBansFearFOMOAndFateLoading() {
        XCTAssertTrue(OnboardingChartBuilding.bannedFragments.contains("大凶"))
        XCTAssertTrue(OnboardingChartBuilding.bannedFragments.contains("FOMO"))
        XCTAssertTrue(OnboardingChartBuilding.bannedFragments.contains("命運正在載入"))
        XCTAssertFalse(OnboardingChartBuilding.isCopySafe("今日大凶"))
        XCTAssertFalse(OnboardingChartBuilding.isCopySafe("your fate is loading"))
        XCTAssertFalse(OnboardingChartBuilding.isCopySafe("升級解鎖雙盤"))
    }

    func testCityPersonalizationNeverInventDayMaster() {
        XCTAssertEqual(
            OnboardingChartBuilding.cityLineZh(cityNameZh: "台北"),
            "以台北為起點"
        )
        XCTAssertNil(OnboardingChartBuilding.cityLineZh(cityNameZh: nil))
        XCTAssertNil(OnboardingChartBuilding.cityLineZh(cityNameZh: "未知"))
        XCTAssertNil(OnboardingChartBuilding.cityLineZh(cityNameZh: "  "))
        // Wait copy catalog must not claim 日主 / invented 命宮主星 before compute.
        for beat in OnboardingChartBuilding.beats {
            XCTAssertFalse(beat.zh.contains("日主"))
            XCTAssertFalse(beat.zh.contains("壬水"))
            XCTAssertFalse(beat.zh.contains("紫微天府"))
        }
    }

    func testStageTimerNeverMarksReady() {
        XCTAssertFalse(OnboardingChartBuildingTiming.timerMayMarkReady())
        XCTAssertEqual(OnboardingChartBuildingTiming.nextBeatIndex(from: 0), 1)
        XCTAssertEqual(OnboardingChartBuildingTiming.nextBeatIndex(from: 3), nil)
        XCTAssertFalse(OnboardingChartBuildingTiming.shouldEnterAmbient(elapsed: 11.9))
        XCTAssertTrue(OnboardingChartBuildingTiming.shouldEnterAmbient(elapsed: 12.0))
        XCTAssertEqual(
            OnboardingChartBuildingTiming.finalHoldSeconds(reduceMotion: false),
            OnboardingChartBuilding.finalHoldSeconds
        )
        XCTAssertEqual(
            OnboardingChartBuildingTiming.finalHoldSeconds(reduceMotion: true),
            OnboardingChartBuilding.reduceMotionHoldSeconds
        )
    }

    func testControllerExitOnlyAfterMarkReady() async {
        let controller = OnboardingChartBuildingController()
        controller.start(cityNameZh: "香港")
        XCTAssertEqual(controller.phase, .building(beat: 0))
        XCTAssertFalse(controller.canExitToReveal)

        // Stage ticks advance copy but never exit.
        controller.advanceBeatTick()
        XCTAssertEqual(controller.beatIndex, 1)
        XCTAssertFalse(controller.canExitToReveal)
        XCTAssertNotEqual(controller.phase, .ready)

        await controller.markReady(reduceMotion: true)
        XCTAssertEqual(controller.phase, .ready)
        XCTAssertTrue(controller.canExitToReveal)
        XCTAssertNotNil(controller.readyElapsedMs)
    }

    func testControllerFailureOffersSoftRetry() {
        let controller = OnboardingChartBuildingController()
        controller.start(cityNameZh: nil)
        controller.markFailed(message: "網路暫時無法排盤")
        if case .failed(let message) = controller.phase {
            XCTAssertTrue(message.contains("排盤") || message.contains("網路"))
        } else {
            XCTFail("Expected failed phase")
        }
        XCTAssertFalse(controller.canExitToReveal)
        controller.retry(cityNameZh: nil)
        XCTAssertEqual(controller.phase, .building(beat: 0))
    }

    func testOnboardingViewWiresBuildingBeforeReveal() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/OnboardingView.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("OnboardingChartBuildingView"))
        XCTAssertTrue(source.contains("buildingChartsStep"))
        XCTAssertTrue(source.contains("chartBuildingController"))
        XCTAssertTrue(source.contains("totalSteps = 11"))
        XCTAssertTrue(source.contains("buildingChartsStep = 7"))
        XCTAssertTrue(source.contains("revealStep = 8"))
        XCTAssertTrue(source.contains("climaxStep = 10"))
        XCTAssertTrue(source.contains("markReady(reduceMotion:"))
        XCTAssertTrue(source.contains("trackBirthSubmit"))
        // No OS / Apple / friends / paywall on building surface branch.
        let range = source.range(of: "if step == buildingChartsStep")!
        let after = source[range.lowerBound...]
        let end = after.range(of: "} else if step == revealStep")?.lowerBound ?? after.endIndex
        let body = String(after[..<end])
        XCTAssertFalse(body.contains("requestAuthorization"))
        XCTAssertFalse(body.contains("SoftPaywall"))
        XCTAssertFalse(body.contains("SignInWithApple"))
        XCTAssertFalse(body.contains("UNUserNotificationCenter"))
    }

    func testBuildingViewReduceMotionAndAccessibility() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/OnboardingChartBuildingView.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("reduceMotion"))
        XCTAssertTrue(source.contains("staticTaiji") || source.contains("TaijiDisk"))
        XCTAssertTrue(source.contains("accessibilityIdentifier(\"onboarding.chartBuilding.root\")"))
        XCTAssertTrue(source.contains("UIAccessibility.post") || source.contains("announcement"))
        XCTAssertTrue(source.contains("還在為你排盤") || source.contains("ambientZh"))
        XCTAssertFalse(source.contains("requestAuthorization"))
        XCTAssertFalse(source.contains("SoftPaywall"))
        XCTAssertFalse(source.contains("StoreKit"))
    }

    func testAnalyticsEventsExistOutsideCoreFunnel() {
        XCTAssertEqual(
            AnalyticsEvent.onboardingChartBuildingShown.rawValue,
            "onboarding_chart_building_shown"
        )
        XCTAssertEqual(
            AnalyticsEvent.onboardingChartBuildingReadyMs.rawValue,
            "onboarding_chart_building_ready_ms"
        )
        XCTAssertEqual(
            AnalyticsEvent.onboardingChartBuildingFailed.rawValue,
            "onboarding_chart_building_failed"
        )
        XCTAssertEqual(AnalyticsEvent.onboardingChartBuildingShown.titleZh, "顯示排盤中")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingChartBuildingShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingChartBuildingReadyMs))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingChartBuildingFailed))
    }

    func testTrackHelpersFireDistinctEvents() {
        let memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defer { AnalyticsService.install(NoOpAnalyticsClient()) }

        AnalyticsService.shared.trackOnboardingChartBuildingShown()
        AnalyticsService.shared.trackOnboardingChartBuildingReadyMs(1234)
        AnalyticsService.shared.trackOnboardingChartBuildingFailed()

        XCTAssertEqual(memory.count(of: .onboardingChartBuildingShown), 1)
        XCTAssertEqual(memory.count(of: .onboardingChartBuildingReadyMs), 1)
        XCTAssertEqual(memory.count(of: .onboardingChartBuildingFailed), 1)
        let ready = memory.events.first { $0.name == AnalyticsEvent.onboardingChartBuildingReadyMs.rawValue }
        XCTAssertEqual(ready?.properties["ready_ms"], "1234")
        XCTAssertEqual(memory.events[0].properties["surface"], "onboarding_chart_building")
    }
}
