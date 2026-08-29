import XCTest
@testable import NorthStar

/// NS-25 — App shell 5-tab navigation acceptance coverage.
final class AppTabShellTests: XCTestCase {

    // MARK: - Tabs: 命盤 / 每日 / 合盤 / 探索 / 我的

    func testTabOrderMatchesProductSpecSection32() {
        XCTAssertEqual(
            AppTab.orderedTitlesZh,
            ["命盤", "每日", "合盤", "探索", "我的"]
        )
        XCTAssertEqual(AppTab.allCases.count, 5)
        XCTAssertEqual(AppTab.charts.rawValue, 0)
        XCTAssertEqual(AppTab.daily.rawValue, 1)
        XCTAssertEqual(AppTab.match.rawValue, 2)
        XCTAssertEqual(AppTab.explore.rawValue, 3)
        XCTAssertEqual(AppTab.profile.rawValue, 4)
    }

    func testTabTitlesAreTraditionalChinese() {
        for tab in AppTab.allCases {
            XCTAssertFalse(tab.titleZh.isEmpty)
            // Spec labels — no simplified-only substitutes.
            XCTAssertEqual(tab.titleZh.unicodeScalars.contains(where: { $0.value > 0x4E00 }), true)
        }
        XCTAssertEqual(AppTab.charts.titleZh, "命盤")
        XCTAssertEqual(AppTab.explore.titleZh, "探索")
        XCTAssertEqual(AppTab.profile.titleZh, "我的")
    }

    // MARK: - Explore placeholder allowed in MVP

    func testExploreIsDedicatedTabWithPlaceholderRole() {
        XCTAssertEqual(AppTab.explore.titleZh, "探索")
        XCTAssertEqual(AppTab.explore.deepLinkSlug, "explore")
        // Explore sits between 合盤 and 我的 (Spec §3.2).
        XCTAssertEqual(AppTab.explore.rawValue, AppTab.match.rawValue + 1)
        XCTAssertEqual(AppTab.explore.rawValue, AppTab.profile.rawValue - 1)
    }

    // MARK: - Deep link / state restored on relaunch

    func testDeepLinkEnglishSlugs() {
        XCTAssertEqual(AppTab.from(url: URL(string: "northstar://tab/charts")!), .charts)
        XCTAssertEqual(AppTab.from(url: URL(string: "northstar://tab/daily")!), .daily)
        XCTAssertEqual(AppTab.from(url: URL(string: "northstar://tab/match")!), .match)
        XCTAssertEqual(AppTab.from(url: URL(string: "northstar://tab/explore")!), .explore)
        XCTAssertEqual(AppTab.from(url: URL(string: "northstar://tab/profile")!), .profile)
    }

    func testDeepLinkTraditionalChineseTitles() {
        XCTAssertEqual(AppTab.from(url: URL(string: "northstar://tab/命盤")!), .charts)
        XCTAssertEqual(AppTab.from(url: URL(string: "northstar://tab/每日")!), .daily)
        XCTAssertEqual(AppTab.from(url: URL(string: "northstar://tab/合盤")!), .match)
        XCTAssertEqual(AppTab.from(url: URL(string: "northstar://tab/探索")!), .explore)
        XCTAssertEqual(AppTab.from(url: URL(string: "northstar://tab/我的")!), .profile)
    }

    func testDeepLinkHostShorthandAndBeichenScheme() {
        XCTAssertEqual(AppTab.from(url: URL(string: "northstar://daily")!), .daily)
        XCTAssertEqual(AppTab.from(url: URL(string: "beichen://tab/charts")!), .charts)
        XCTAssertNil(AppTab.from(url: URL(string: "https://example.com/tab/charts")!))
        XCTAssertNil(AppTab.from(url: URL(string: "northstar://tab/unknown")!))
    }

    func testCanonicalDeepLinkURLRoundTrip() {
        for tab in AppTab.allCases {
            XCTAssertEqual(AppTab.from(url: tab.deepLinkURL), tab)
        }
    }

    @MainActor
    func testSelectedTabPersistsAcrossStoreRelaunch() {
        let suite = "northstar.tests.apptab.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer {
            defaults.removePersistentDomain(forName: suite)
        }

        let first = AppNavigationStore(defaults: defaults)
        XCTAssertEqual(first.selectedTab, .charts, "Default landing tab is 命盤")

        first.selectedTab = .match
        XCTAssertEqual(defaults.integer(forKey: AppTab.persistenceKey), AppTab.match.rawValue)

        let relaunched = AppNavigationStore(defaults: defaults)
        XCTAssertEqual(relaunched.selectedTab, .match)

        relaunched.selectedTab = .daily
        relaunched.reloadFromPersistence()
        XCTAssertEqual(relaunched.selectedTab, .daily)
    }

    @MainActor
    func testOpenURLUpdatesSelectedTab() {
        let suite = "northstar.tests.deeplink.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = AppNavigationStore(defaults: defaults)
        XCTAssertTrue(store.open(url: URL(string: "northstar://tab/explore")!))
        XCTAssertEqual(store.selectedTab, .explore)
        XCTAssertFalse(store.open(url: URL(string: "https://evil.example/tab/charts")!))
        XCTAssertEqual(store.selectedTab, .explore, "Invalid URL must not change tab")
    }

    func testRestoredFallsBackToChartsForInvalidRaw() {
        XCTAssertEqual(AppTab.restored(rawValue: nil), .charts)
        XCTAssertEqual(AppTab.restored(rawValue: 99), .charts)
        XCTAssertEqual(AppTab.restored(rawValue: -1), .charts)
        XCTAssertEqual(AppTab.restored(rawValue: 2), .match)
    }

    // MARK: - Tab bar styled per 水墨 design system

    func testInkTabBarTokensMatchProductSpec41() {
        let tokens = InkTabBarAppearance.tokenHexSnapshot
        XCTAssertEqual(tokens["ink"], "#1A1A1A")
        XCTAssertEqual(tokens["cinnabar"], "#C41E3A")
        XCTAssertEqual(tokens["gold"], "#D4AF37")
        XCTAssertEqual(tokens["parchment"], "#F5F0E8")
        XCTAssertEqual(tokens["void"], "#0C0C0C")
    }

    // MARK: - Dual 八字 + 紫微 available from 命盤 at launch

    func testDualChartSystemsAvailableFromChartsTabAtLaunch() {
        XCTAssertTrue(ChartLaunchSystems.isDualAvailableAtLaunch)
        XCTAssertEqual(ChartLaunchSystems.titlesZh, ["八字", "紫微"])
        XCTAssertEqual(
            ChartHomeView.ChartSystem.allCases.map(\.rawValue),
            ChartLaunchSystems.titlesZh
        )
    }

    func testURLSchemesRegisteredContract() {
        XCTAssertTrue(AppTab.urlSchemes.contains("northstar"))
        XCTAssertTrue(AppTab.urlSchemes.contains("beichen"))
    }
}
