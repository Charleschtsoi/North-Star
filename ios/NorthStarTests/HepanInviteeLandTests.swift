import XCTest
@testable import NorthStar

/// NS-132 — invitee calm land → wow → informed accept contracts.
final class HepanInviteeLandTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: "hepan.invitee.land.tests.\(UUID().uuidString)")
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: defaults.suiteName!)
        defaults = nil
        super.tearDown()
    }

    func testDefaultIntentIsFriendshipNeverSoulmate() {
        XCTAssertEqual(HepanInviteeLand.defaultIntent, .friendship)
        XCTAssertEqual(HepanInviteeLand.SoftCopy.intentLineZh, "關係方向：友情（可之後再調整）")
        XCTAssertFalse(HepanInviteeLand.SoftCopy.intentLineZh.contains("靈魂伴侶"))
        XCTAssertFalse(HepanInviteeLand.SoftCopy.intentLineZh.lowercased().contains("soulmate"))
    }

    func testAfterAcceptCopyCoversSummaryFullOptInAndRevoke() {
        XCTAssertTrue(HepanInviteeLand.SoftCopy.afterSummaryZh.contains("合盤摘要"))
        XCTAssertTrue(HepanInviteeLand.SoftCopy.afterFullZh.contains("雙方"))
        XCTAssertTrue(HepanInviteeLand.SoftCopy.afterRevokeZh.contains("解除"))
        XCTAssertTrue(HepanInviteeLand.SoftCopy.afterRevokeZh.contains("命盤"))
        XCTAssertFalse(HepanInviteeLand.SoftCopy.afterRevokeZh.contains("刪除你自己的命盤") == false)
        XCTAssertTrue(HepanInviteeLand.SoftCopy.afterRevokeZh.contains("不會刪除你自己的命盤"))
    }

    func testSoftCopyBansFearPaywallContactsFragments() {
        for text in HepanInviteeLand.allSoftCopyStrings {
            XCTAssertFalse(
                HepanInviteeLand.containsBannedFragment(text),
                "Banned fragment in: \(text)"
            )
        }
    }

    func testInitialStepMatrix() {
        XCTAssertEqual(
            HepanInviteeLand.initialStep(hasChart: false, landSeen: false),
            .land
        )
        XCTAssertEqual(
            HepanInviteeLand.initialStep(hasChart: false, landSeen: true),
            .birthNeeded
        )
        XCTAssertEqual(
            HepanInviteeLand.initialStep(hasChart: true, landSeen: false),
            .land
        )
        XCTAssertEqual(
            HepanInviteeLand.initialStep(hasChart: true, landSeen: true),
            .informedAccept
        )
    }

    func testStepTransitions() {
        XCTAssertEqual(HepanInviteeLand.stepAfterLand(hasChart: true), .wow)
        XCTAssertEqual(HepanInviteeLand.stepAfterLand(hasChart: false), .birthNeeded)
        XCTAssertEqual(HepanInviteeLand.stepAfterBirthReady(), .wow)
        XCTAssertEqual(HepanInviteeLand.stepAfterWow(), .informedAccept)
        XCTAssertTrue(HepanInviteeLand.canAccept(hasChart: true))
        XCTAssertFalse(HepanInviteeLand.canAccept(hasChart: false))
    }

    func testFreeFirstFriendshipNeverAllowsPaywallGate() {
        XCTAssertFalse(
            HepanInviteeLand.allowsPaywallOnAccept(isFreeFirstFriendship: true)
        )
        XCTAssertTrue(
            HepanInviteeLand.allowsPaywallOnAccept(isFreeFirstFriendship: false)
        )
    }

    func testLandSeenPersistencePerToken() {
        let token = "tok_abc"
        XCTAssertFalse(HepanInviteeLand.hasSeenLand(token: token, defaults: defaults))
        HepanInviteeLand.markLandSeen(token: token, defaults: defaults)
        XCTAssertTrue(HepanInviteeLand.hasSeenLand(token: token, defaults: defaults))
        XCTAssertFalse(HepanInviteeLand.hasSeenLand(token: "other", defaults: defaults))
    }

    func testInviterLabelFallback() {
        XCTAssertEqual(
            HepanInviteeLand.inviterLabel(displayName: "阿明", username: "ming", language: .zhHant),
            "阿明"
        )
        XCTAssertEqual(
            HepanInviteeLand.inviterLabel(displayName: "  ", username: "ming", language: .zhHant),
            "ming"
        )
        XCTAssertEqual(
            HepanInviteeLand.inviterLabel(displayName: nil, username: nil, language: .zhHant),
            HepanInviteeLand.SoftCopy.inviterFallbackZh
        )
    }

    func testAnalyticsNames() {
        XCTAssertEqual(HepanInviteeLand.AnalyticsName.landOpen, "hepan_invitee_land_open")
        XCTAssertEqual(HepanInviteeLand.AnalyticsName.wowShown, "hepan_invitee_wow_shown")
        XCTAssertEqual(HepanInviteeLand.AnalyticsName.accept, "hepan_invitee_accept")
        XCTAssertEqual(HepanInviteeLand.AnalyticsName.deferEvent, "hepan_invitee_defer")
        XCTAssertEqual(AnalyticsEvent.hepanInviteeLandOpen.rawValue, "hepan_invitee_land_open")
        XCTAssertEqual(AnalyticsEvent.hepanInviteeWowShown.rawValue, "hepan_invitee_wow_shown")
        XCTAssertEqual(AnalyticsEvent.hepanInviteeAccept.rawValue, "hepan_invitee_accept")
        XCTAssertEqual(AnalyticsEvent.hepanInviteeDefer.rawValue, "hepan_invitee_defer")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanInviteeLandOpen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanInviteeAccept))
    }

    func testNavigationDeepLinkOpensInviteeLand() {
        let nav = AppNavigationStore(defaults: defaults)
        let url = URL(string: "\(HepanInviteLink.prefix)inviteeTok99")!
        XCTAssertTrue(nav.open(url: url))
        XCTAssertEqual(nav.pendingHepanInviteToken, "inviteeTok99")
        XCTAssertEqual(nav.selectedTab, .match)
        XCTAssertTrue(nav.hasPendingHepanInviteeLand)
        nav.clearPendingHepanInviteToken()
        XCTAssertNil(nav.pendingHepanInviteToken)
        XCTAssertNil(defaults.string(forKey: AppNavigationStore.pendingHepanInviteTokenKey))
    }

    func testPendingTokenSurvivesRelaunchDefaults() {
        let nav = AppNavigationStore(defaults: defaults)
        nav.openHepanInviteeLand(token: "persistTok")
        let restored = AppNavigationStore(defaults: defaults)
        XCTAssertEqual(restored.pendingHepanInviteToken, "persistTok")
    }

    func testForbiddenPermissionPromptsListed() {
        XCTAssertTrue(HepanInviteeLand.forbiddenPermissionPrompts.contains("CNContactStore"))
        XCTAssertTrue(HepanInviteeLand.forbiddenPermissionPrompts.contains("UNUserNotificationCenter"))
    }
}
