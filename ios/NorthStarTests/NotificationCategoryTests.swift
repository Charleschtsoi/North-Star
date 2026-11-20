import XCTest
@testable import NorthStar

/// NS-115 — purpose-driven push category prefs (晨間 / 晚間) with benefit copy.
final class NotificationCategoryTests: XCTestCase {

    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: "northstar.daily.remindersEnabled")
        UserDefaults.standard.removeObject(forKey: "northstar.push.eveningWindDown")
    }

    // MARK: - AC: MVP categories + titles / benefit copy

    func testMvpCategoriesAreMorningAndEveningOnly() {
        XCTAssertEqual(
            NotificationCategory.mvpCategories,
            [.morningDaily, .eveningWindDown]
        )
        XCTAssertEqual(NotificationCategory.morningDaily.titleZh, "晨間指引")
        XCTAssertEqual(NotificationCategory.eveningWindDown.titleZh, "晚間收束")
        XCTAssertEqual(
            NotificationCategory.morningDaily.benefitZh,
            "每天一句今日指引，選你有空的早晨片刻"
        )
        XCTAssertEqual(
            NotificationCategory.eveningWindDown.benefitZh,
            "可選的今晚收束——不會打擾你的睡眠時段"
        )
        XCTAssertFalse(NotificationCategory.eveningDefaultEnabled)
        // No marketing / promo / 升級 category in MVP.
        for cat in NotificationCategory.mvpCategories {
            for banned in NotificationCategory.bannedPrefsChromeFragments {
                XCTAssertFalse(cat.titleZh.contains(banned))
                XCTAssertFalse(cat.benefitZh.contains(banned))
                XCTAssertFalse(cat.titleEn.localizedCaseInsensitiveContains(banned))
            }
        }
    }

    func testBilingualBenefitCopy() {
        XCTAssertEqual(
            NotificationCategory.morningDaily.title(language: .zhHant),
            "晨間指引"
        )
        XCTAssertEqual(
            NotificationCategory.morningDaily.title(language: .en),
            "Morning guidance"
        )
        XCTAssertTrue(
            NotificationCategory.eveningWindDown.benefit(language: .en)
                .localizedCaseInsensitiveContains("evening")
        )
    }

    // MARK: - AC: independent enable flags

    func testCategoryEnableFlagsAreIndependent() {
        NotificationCategory.morningDaily.isEnabled = true
        NotificationCategory.eveningWindDown.isEnabled = false
        XCTAssertTrue(DailyReminderScheduler.isEnabled)
        XCTAssertFalse(PushCadenceSettings.eveningWindDownEnabled)

        NotificationCategory.eveningWindDown.isEnabled = true
        NotificationCategory.morningDaily.isEnabled = false
        XCTAssertFalse(DailyReminderScheduler.isEnabled)
        XCTAssertTrue(PushCadenceSettings.eveningWindDownEnabled)
        // Turning morning off must not clear evening.
        XCTAssertEqual(NotificationCategory.eveningWindDown.analyticsKey, "evening")
        XCTAssertEqual(NotificationCategory.morningDaily.analyticsKey, "morning")
    }

    func testDisableMorningDoesNotClearEveningPendingIds() {
        XCTAssertEqual(
            NotificationCategory.morningDaily.pendingIdentifiers,
            [DailyReminderScheduler.notificationID]
        )
        XCTAssertEqual(
            NotificationCategory.eveningWindDown.pendingIdentifiers,
            [DailyReminderScheduler.eveningNotificationID]
        )
        XCTAssertNotEqual(
            DailyReminderScheduler.notificationID,
            DailyReminderScheduler.eveningNotificationID
        )
    }

    // MARK: - AC: soft-ask morning-only promise

    func testSoftAskPromisesMorningCategoryOnly() {
        XCTAssertTrue(
            NotificationCategorySoftAskPromise.morningOnlyZh.contains("晨間指引")
        )
        XCTAssertTrue(
            NotificationCategorySoftAskPromise.morningOnlyZh.contains("晚間收束")
        )
        XCTAssertTrue(
            NotificationCategorySoftAskPromise.morningOnlyEn
                .localizedCaseInsensitiveContains("morning")
        )
        for fragment in NotificationCategorySoftAskPromise.bannedEveningBundleFragments {
            XCTAssertFalse(
                NotificationCategorySoftAskPromise.morningOnlyZh
                    .localizedCaseInsensitiveContains(fragment)
            )
            XCTAssertFalse(
                NotificationCategorySoftAskPromise.morningOnlyEn
                    .localizedCaseInsensitiveContains(fragment)
            )
        }
        XCTAssertEqual(
            NotificationSoftAskCopy.promiseZh,
            NotificationCategorySoftAskPromise.morningOnlyZh
        )
    }

    // MARK: - AC: Profile wires category prefs (source contract)

    func testProfileWiresCategoryPrefsWithoutFOMOBadge() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let profile = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/ProfileView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(profile.contains("section(\"通知\")"))
        XCTAssertTrue(profile.contains("NotificationCategory.morningDaily"))
        XCTAssertTrue(profile.contains("NotificationCategory.eveningWindDown"))
        XCTAssertTrue(profile.contains("trackPushCategoryToggled"))
        XCTAssertTrue(profile.contains("disableMorningCategory"))
        XCTAssertFalse(profile.contains("disabled(!remindersOn)"))
        // No unread red-dot FOMO chrome.
        for banned in ["紅點", "未讀徽章", "upgrade badge"] {
            XCTAssertFalse(profile.contains(banned))
        }
        // Cooldown still surfaces on morning row (NS-114).
        XCTAssertTrue(profile.contains("profile.pushCooldownStatus"))
        XCTAssertTrue(profile.contains("quietHours"))
    }

    func testSchedulerSchedulesEveningWhenMorningOff() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let scheduler = try String(
            contentsOf: root.appendingPathComponent(
                "NorthStar/Services/DailyReminderScheduler.swift"
            ),
            encoding: .utf8
        )
        XCTAssertTrue(scheduler.contains("morningOn || eveningOn"))
        XCTAssertTrue(scheduler.contains("disableMorningCategory"))
        XCTAssertTrue(scheduler.contains("disableEveningCategory"))
        XCTAssertTrue(scheduler.contains("NS-115"))
    }

    // MARK: - AC: analytics

    func testPushCategoryToggledAnalytics() {
        XCTAssertEqual(
            AnalyticsEvent.pushCategoryToggled.rawValue,
            "push_category_toggled"
        )
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushCategoryToggled))
        // Correlate with push_opt_out (same prefs surface).
        XCTAssertEqual(AnalyticsEvent.pushOptOut.rawValue, "push_opt_out")
        AnalyticsService.shared.trackPushCategoryToggled(
            category: .morningDaily,
            enabled: false
        )
        AnalyticsService.shared.trackPushCategoryToggled(
            category: .eveningWindDown,
            enabled: true
        )
    }
}
