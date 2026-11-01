import XCTest
@testable import NorthStar

/// NS-96 — soft widget-install education after first Daily value.
@MainActor
final class WidgetInstallEducationTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        suiteName = "northstar.tests.widgetEdu.\(UUID().uuidString)"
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

    // MARK: - AC: once after Daily value; never before; never while Pause / active widget

    func testBlockedBeforeDailyValue() {
        XCTAssertFalse(
            WidgetInstallEducation.shouldShow(
                dailyValueDone: false,
                isPaused: false,
                hasActiveWidget: false,
                isCompleted: false
            )
        )
    }

    func testAllowedAfterRitualWhenNoWidget() {
        XCTAssertTrue(
            WidgetInstallEducation.evaluate(
                ritualComplete: true,
                isPaused: false,
                hasActiveWidget: false,
                defaults: defaults
            )
        )
    }

    func testSkippedWhenPaused() {
        XCTAssertFalse(
            WidgetInstallEducation.shouldShow(
                dailyValueDone: true,
                isPaused: true,
                hasActiveWidget: false,
                isCompleted: false
            )
        )
    }

    func testSkippedWhenActiveWidget() {
        XCTAssertFalse(
            WidgetInstallEducation.shouldShow(
                dailyValueDone: true,
                isPaused: false,
                hasActiveWidget: true,
                isCompleted: false
            )
        )
    }

    func testOnceOnlyAfterCompleted() {
        XCTAssertTrue(
            WidgetInstallEducation.evaluate(
                ritualComplete: true,
                isPaused: false,
                hasActiveWidget: false,
                defaults: defaults
            )
        )
        WidgetInstallEducation.markCompleted(defaults: defaults)
        XCTAssertFalse(
            WidgetInstallEducation.evaluate(
                ritualComplete: true,
                isPaused: false,
                hasActiveWidget: false,
                defaults: defaults
            )
        )
    }

    func testInstalledTrackedFiresOnce() {
        XCTAssertTrue(WidgetInstallEducation.markInstalledTracked(defaults: defaults))
        XCTAssertFalse(WidgetInstallEducation.markInstalledTracked(defaults: defaults))
        XCTAssertTrue(WidgetInstallEducation.hasTrackedInstall(defaults: defaults))
    }

    // MARK: - AC: copy — identity + headline + ≤2 steps; Lock/Home optional; teaser only

    func testCopyCompositionBilingualAndCalm() {
        let zh = WidgetInstallEducationCopy.resolve(language: .zhHant)
        XCTAssertEqual(zh.headline, "把今日指引放在桌面")
        XCTAssertEqual(zh.primaryCTA, "我知道了")
        XCTAssertEqual(zh.secondaryCTA, "稍後")
        XCTAssertTrue(zh.teaser.contains("身份") || zh.teaser.contains("首句"))
        XCTAssertTrue(zh.teaser.contains("不是完整每日"))
        XCTAssertTrue(zh.step1.contains("北辰") || zh.step1.contains("小組件") || zh.step1.contains("主畫面"))
        XCTAssertTrue(zh.step2.contains("鎖定") || zh.step2.contains("主畫面"))
        XCTAssertFalse(zh.step2.contains("必須兩個") || zh.step2.contains("兩者都"))

        let en = WidgetInstallEducationCopy.resolve(language: .en)
        XCTAssertEqual(en.primaryCTA, "Got it")
        XCTAssertEqual(en.secondaryCTA, "Later")
        XCTAssertTrue(en.step2.lowercased().contains("lock") || en.step2.lowercased().contains("home"))
        XCTAssertTrue(en.teaser.lowercased().contains("never the full") || en.teaser.contains("first sentence"))

        for fragment in WidgetInstallEducation.bannedCopyFragments {
            XCTAssertFalse(zh.headline.contains(fragment), fragment)
            XCTAssertFalse(zh.teaser.contains(fragment), fragment)
            XCTAssertFalse(zh.step1.contains(fragment), fragment)
            XCTAssertFalse(zh.step2.contains(fragment), fragment)
            XCTAssertFalse(en.headline.contains(fragment), fragment)
            XCTAssertFalse(en.teaser.contains(fragment), fragment)
        }
        XCTAssertFalse(zh.headline.lowercased().contains("live activ"))
        XCTAssertFalse(en.teaser.lowercased().contains("live activ"))
    }

    // MARK: - AC: analytics outside coreFunnel

    func testAnalyticsEventNames() {
        XCTAssertEqual(AnalyticsEvent.widgetEduShown.rawValue, "widget_edu_shown")
        XCTAssertEqual(AnalyticsEvent.widgetEduDismiss.rawValue, "widget_edu_dismiss")
        XCTAssertEqual(AnalyticsEvent.widgetEduDone.rawValue, "widget_edu_done")
        XCTAssertEqual(AnalyticsEvent.widgetInstalled.rawValue, "widget_installed")
        XCTAssertEqual(WidgetInstallEducation.AnalyticsName.shown, "widget_edu_shown")

        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.widgetEduShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.widgetEduDismiss))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.widgetEduDone))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.widgetInstalled))
    }

    func testAnalyticsHelpersFire() {
        AnalyticsService.shared.trackWidgetEduShown(trigger: "ritual_complete")
        AnalyticsService.shared.trackWidgetEduDismiss()
        AnalyticsService.shared.trackWidgetEduDone()
        AnalyticsService.shared.trackWidgetInstalled()

        XCTAssertEqual(memory.count(of: .widgetEduShown), 1)
        XCTAssertEqual(memory.count(of: .widgetEduDismiss), 1)
        XCTAssertEqual(memory.count(of: .widgetEduDone), 1)
        XCTAssertEqual(memory.count(of: .widgetInstalled), 1)
        XCTAssertEqual(memory.events.first?.properties["trigger"], "ritual_complete")
    }

    // MARK: - Source contracts

    func testDailyHomeWiresWidgetEducation() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/DailyHomeView.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("WidgetInstallEducationSheet"))
        XCTAssertTrue(source.contains("considerWidgetInstallEducation"))
        XCTAssertTrue(source.contains("handleWidgetEduDone"))
        XCTAssertTrue(source.contains("handleWidgetEduLater"))
        XCTAssertTrue(source.contains("GuidancePauseSettings.isPaused"))
        XCTAssertTrue(source.contains("fetchHasActiveWidget"))
        // Never pitch Live Activities on this path.
        XCTAssertFalse(source.contains("Live Activity"))
        XCTAssertFalse(source.contains("LiveActivity"))
    }

    func testSheetSourceHasIdentityHeadlineStepsCTAs() throws {
        let path = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/WidgetInstallEducationSheet.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertTrue(source.contains("widgetEdu.identity"))
        XCTAssertTrue(source.contains("widgetEdu.headline"))
        XCTAssertTrue(source.contains("widgetEdu.step1"))
        XCTAssertTrue(source.contains("widgetEdu.step2"))
        XCTAssertTrue(source.contains("widgetEdu.primaryCTA"))
        XCTAssertTrue(source.contains("widgetEdu.secondaryCTA"))
        XCTAssertTrue(source.contains("InkWashBackground"))
        let body = source
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        XCTAssertFalse(body.lowercased().contains("streak"))
        XCTAssertFalse(body.contains("Badge("))
    }
}
