import XCTest
@testable import NorthStar

/// NS-104 — 合盤 soft invite after first Daily value (post-defer).
@MainActor
final class HepanSoftInviteTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        suiteName = "northstar.tests.hepanSoft.\(UUID().uuidString)"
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

    // MARK: - AC: trigger after Daily value; never before ritual

    func testBlockedBeforeRitualComplete() {
        XCTAssertFalse(
            HepanSoftInvite.shouldShow(
                ritualComplete: false,
                acceptedFriendshipCount: 0,
                shownCount: 0,
                lastShownAt: nil,
                manualMatchVisited: false,
                isCompleted: false
            )
        )
    }

    func testAllowedAfterRitualWhenNoFriends() {
        XCTAssertTrue(
            HepanSoftInvite.evaluate(
                ritualComplete: true,
                acceptedFriendshipCount: 0,
                defaults: defaults
            )
        )
    }

    // MARK: - AC: ≥1 accepted friendship → never show

    func testSkippedWhenAcceptedFriendshipExists() {
        XCTAssertFalse(
            HepanSoftInvite.shouldShow(
                ritualComplete: true,
                acceptedFriendshipCount: 1,
                shownCount: 0,
                lastShownAt: nil,
                manualMatchVisited: false,
                isCompleted: false
            )
        )
    }

    // MARK: - AC: dismiss → quiet ≥7 days; max 2 automatic shows

    func testDismissThenRetryAfterSevenDaysCapTwo() {
        XCTAssertTrue(
            HepanSoftInvite.evaluate(
                ritualComplete: true,
                acceptedFriendshipCount: 0,
                defaults: defaults
            )
        )
        let firstShown = Date(timeIntervalSince1970: 1_700_000_000)
        HepanSoftInvite.recordPresented(at: firstShown, defaults: defaults)
        HepanSoftInvite.dismiss(defaults: defaults)

        // Immediately after dismiss — no second show.
        XCTAssertFalse(
            HepanSoftInvite.evaluate(
                ritualComplete: true,
                acceptedFriendshipCount: 0,
                now: firstShown.addingTimeInterval(86_400),
                defaults: defaults
            )
        )

        let retryDay = Calendar.current.date(byAdding: .day, value: 7, to: firstShown)!
        XCTAssertTrue(
            HepanSoftInvite.evaluate(
                ritualComplete: true,
                acceptedFriendshipCount: 0,
                now: retryDay,
                defaults: defaults
            )
        )

        // Second presentation exhausts budget.
        HepanSoftInvite.recordPresented(at: retryDay, defaults: defaults)
        HepanSoftInvite.dismiss(defaults: defaults)
        XCTAssertTrue(HepanSoftInvite.isCompleted(defaults: defaults))
        XCTAssertFalse(
            HepanSoftInvite.evaluate(
                ritualComplete: true,
                acceptedFriendshipCount: 0,
                now: retryDay.addingTimeInterval(86_400 * 14),
                defaults: defaults
            )
        )
    }

    // MARK: - AC: manual 合盤 visit / accept seals further soft invites

    func testManualMatchVisitSealsSoftInvite() {
        HepanSoftInvite.markManualMatchVisit(defaults: defaults)
        XCTAssertFalse(
            HepanSoftInvite.evaluate(
                ritualComplete: true,
                acceptedFriendshipCount: 0,
                defaults: defaults
            )
        )
    }

    func testAcceptSealsAndDoesNotRequestContacts() {
        HepanSoftInvite.recordPresented(defaults: defaults)
        HepanSoftInvite.accept(defaults: defaults)
        XCTAssertTrue(HepanSoftInvite.hasManualMatchVisit(defaults: defaults))
        XCTAssertTrue(HepanSoftInvite.isCompleted(defaults: defaults))
        XCTAssertFalse(
            HepanSoftInvite.evaluate(
                ritualComplete: true,
                acceptedFriendshipCount: 0,
                defaults: defaults
            )
        )
    }

    // MARK: - AC: copy calm / bilingual; ban ranking / fear / paywall

    func testCopyCompositionBilingualAndCalm() {
        let zh = HepanSoftInviteCopy.resolve(language: .zhHant)
        XCTAssertEqual(zh.headline, "想和一位信任的人合盤看看相處節奏？")
        XCTAssertEqual(zh.primaryCTA, "邀請")
        XCTAssertEqual(zh.secondaryCTA, "稍後")
        XCTAssertFalse(zh.body.isEmpty)
        XCTAssertLessThanOrEqual(zh.body.count, 80)

        let en = HepanSoftInviteCopy.resolve(language: .en)
        XCTAssertEqual(en.primaryCTA, "Invite")
        XCTAssertEqual(en.secondaryCTA, "Later")

        for fragment in HepanSoftInvite.bannedCopyFragments {
            XCTAssertFalse(zh.headline.contains(fragment), fragment)
            XCTAssertFalse(zh.body.contains(fragment), fragment)
            XCTAssertFalse(en.headline.lowercased().contains(fragment.lowercased()), fragment)
            XCTAssertFalse(en.body.lowercased().contains(fragment.lowercased()), fragment)
        }
    }

    // MARK: - AC: analytics outside coreFunnel

    func testAnalyticsEventNames() {
        XCTAssertEqual(AnalyticsEvent.hepanSoftInviteShown.rawValue, "hepan_soft_invite_shown")
        XCTAssertEqual(AnalyticsEvent.hepanSoftInviteAccept.rawValue, "hepan_soft_invite_accept")
        XCTAssertEqual(AnalyticsEvent.hepanSoftInviteDismiss.rawValue, "hepan_soft_invite_dismiss")
        XCTAssertEqual(HepanSoftInvite.AnalyticsName.shown, "hepan_soft_invite_shown")

        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanSoftInviteShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanSoftInviteAccept))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanSoftInviteDismiss))
    }

    func testAnalyticsHelpersFire() {
        AnalyticsService.shared.trackHepanSoftInviteShown(trigger: "ritual_complete")
        AnalyticsService.shared.trackHepanSoftInviteAccept()
        AnalyticsService.shared.trackHepanSoftInviteDismiss()

        XCTAssertEqual(memory.count(of: .hepanSoftInviteShown), 1)
        XCTAssertEqual(memory.count(of: .hepanSoftInviteAccept), 1)
        XCTAssertEqual(memory.count(of: .hepanSoftInviteDismiss), 1)
    }

    // MARK: - AC: Daily + Match wiring; no Contacts on accept path

    func testDailyHomeWiresHepanSoftInvite() throws {
        let root = try sourceRoot()
        let daily = try String(contentsOf: root
            .appendingPathComponent("NorthStar/Views/DailyHomeView.swift"), encoding: .utf8)
        XCTAssertTrue(daily.contains("HepanSoftInviteSheet"))
        XCTAssertTrue(daily.contains("considerHepanSoftInvite"))
        XCTAssertTrue(daily.contains("handleHepanSoftInviteAccept"))
        XCTAssertTrue(daily.contains("handleHepanSoftInviteDismiss"))
        XCTAssertTrue(daily.contains("openHepanInviteComposer"))
        let acceptBody = extractFunctionBody(named: "handleHepanSoftInviteAccept", from: daily)
        XCTAssertFalse(acceptBody.contains("CNContact"))
        XCTAssertFalse(acceptBody.contains("requestAccess"))
        XCTAssertFalse(acceptBody.contains("Contacts"))
    }

    func testMatchHomeConsumesPendingInviteComposer() throws {
        let root = try sourceRoot()
        let match = try String(contentsOf: root
            .appendingPathComponent("NorthStar/Views/MatchHomeView.swift"), encoding: .utf8)
        XCTAssertTrue(match.contains("consumePendingSoftInviteComposerIfNeeded"))
        XCTAssertTrue(match.contains("fromSoftInvite"))
        XCTAssertTrue(match.contains("HepanSoftInvite.markManualMatchVisit"))
        XCTAssertFalse(match.contains("CNContactStore"))
    }

    func testSheetComposition() throws {
        let root = try sourceRoot()
        let sheet = try String(contentsOf: root
            .appendingPathComponent("NorthStar/Views/HepanSoftInviteSheet.swift"), encoding: .utf8)
        XCTAssertTrue(sheet.contains("struct HepanSoftInviteSheet"))
        XCTAssertTrue(sheet.contains("hepanSoft.headline"))
        XCTAssertTrue(sheet.contains("hepanSoft.body"))
        XCTAssertTrue(sheet.contains("hepanSoft.primaryCTA"))
        XCTAssertTrue(sheet.contains("hepanSoft.secondaryCTA"))
        XCTAssertTrue(sheet.contains("InkWashBackground"))
    }

    func testNavigationOpensInviteComposer() {
        let nav = AppNavigationStore(defaults: defaults)
        nav.openHepanInviteComposer()
        XCTAssertEqual(nav.selectedTab, .match)
        XCTAssertTrue(nav.pendingHepanInviteComposer)
        XCTAssertTrue(nav.consumePendingHepanInviteComposer())
        XCTAssertFalse(nav.pendingHepanInviteComposer)
    }

    // MARK: - Helpers

    private func sourceRoot() throws -> URL {
        let thisFile = URL(fileURLWithPath: #filePath)
        return thisFile
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func extractFunctionBody(named name: String, from source: String) -> String {
        guard let start = source.range(of: "func \(name)") else { return "" }
        let tail = source[start.lowerBound...]
        guard let open = tail.firstIndex(of: "{") else { return String(tail.prefix(800)) }
        return String(tail[open...].prefix(1200))
    }
}
