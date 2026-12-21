import XCTest
@testable import NorthStar

/// NS-146 — 解除合盤 soft revoke / confirm sheet contracts.
final class HepanRevokeTests: XCTestCase {
    override func tearDown() {
        HepanRevoke.InviteMuteStore.clearAll()
        super.tearDown()
    }

    func testActionAndAgencyCopy() {
        XCTAssertEqual(HepanRevoke.actionZh, "解除合盤")
        XCTAssertEqual(HepanRevoke.agencyLeadZh, "你可以隨時結束。")
        XCTAssertFalse(HepanRevoke.containsBannedFragment(HepanRevoke.agencyLeadZh))
        XCTAssertFalse(HepanRevoke.agencyLeadZh.contains("失去這段緣分"))
        XCTAssertFalse(HepanRevoke.agencyLeadZh.contains("緣盡"))
    }

    func testEffectListCoversSummaryTodayFullChart() {
        let zh = HepanRevoke.effectLines(language: .zhHant)
        XCTAssertTrue(zh.contains(HepanRevoke.effectSummaryZh))
        XCTAssertTrue(zh.contains(HepanRevoke.effectTodayZh))
        XCTAssertTrue(zh.contains(HepanRevoke.effectFullChartZh))
        XCTAssertEqual(zh.count, 3)

        let en = HepanRevoke.effectLines(language: .en)
        XCTAssertEqual(en.count, 3)
    }

    func testConfirmCopyEqualWeightNoBlockBundle() {
        XCTAssertEqual(HepanRevoke.cancelZh, "取消")
        XCTAssertEqual(HepanRevoke.confirmZh, "確認解除")
        XCTAssertEqual(HepanRevoke.muteInvitesZh, "不再接收對方的邀請")
        XCTAssertTrue(HepanRevoke.muteInvitesHintZh.contains("預設"))
        XCTAssertFalse(HepanRevoke.muteInvitesHintZh.contains("也封鎖"))
        for line in [
            HepanRevoke.cancelZh,
            HepanRevoke.confirmZh,
            HepanRevoke.muteInvitesZh,
            HepanRevoke.muteInvitesHintZh,
            HepanRevoke.toastDoneZh,
        ] {
            XCTAssertFalse(HepanRevoke.containsBannedFragment(line))
        }
    }

    func testBannedFragmentsIncludeGuiltAndBirth() {
        XCTAssertTrue(HepanRevoke.containsBannedFragment("也封鎖"))
        XCTAssertTrue(HepanRevoke.containsBannedFragment("失去這段緣分"))
        XCTAssertTrue(HepanRevoke.containsBannedFragment("合盤天數"))
        XCTAssertTrue(HepanRevoke.containsBannedFragment("birth_date"))
        XCTAssertTrue(HepanRevoke.containsBannedFragment("birthDate"))
    }

    func testInviteMuteStoreOptionalSecondary() {
        let id = "friend-mute-1"
        XCTAssertFalse(HepanRevoke.InviteMuteStore.isMuted(friendId: id))
        HepanRevoke.InviteMuteStore.mute(friendId: id)
        XCTAssertTrue(HepanRevoke.InviteMuteStore.isMuted(friendId: id))
        HepanRevoke.InviteMuteStore.mute(friendId: id) // idempotent
        XCTAssertEqual(HepanRevoke.InviteMuteStore.mutedIds().filter { $0 == id }.count, 1)
        HepanRevoke.InviteMuteStore.unmute(friendId: id)
        XCTAssertFalse(HepanRevoke.InviteMuteStore.isMuted(friendId: id))
    }

    func testAnalyticsEventsOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.hepanRevokeOpened.rawValue, HepanRevoke.openedEvent)
        XCTAssertEqual(AnalyticsEvent.hepanRevokeConfirmed.rawValue, HepanRevoke.confirmedEvent)
        XCTAssertEqual(HepanRevoke.openedEvent, "hepan_revoke_opened")
        XCTAssertEqual(HepanRevoke.confirmedEvent, "hepan_revoke_confirmed")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanRevokeOpened))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanRevokeConfirmed))
        XCTAssertEqual(AnalyticsEvent.hepanRevokeOpened.titleZh, "開啟解除合盤")
        XCTAssertEqual(AnalyticsEvent.hepanRevokeConfirmed.titleZh, "確認解除合盤")
    }

    func testToastCopyQuiet() {
        XCTAssertEqual(HepanRevoke.toastDoneZh, "已解除")
        XCTAssertFalse(HepanRevoke.toastDoneZh.contains("緣"))
        XCTAssertFalse(HepanRevoke.toastDoneZh.contains("錯過"))
    }
}
