import XCTest
@testable import NorthStar

/// NS-90 — consent-first 合盤 invite acceptance coverage.
final class HepanInviteTests: XCTestCase {

    func testEmptyStateCTACopyIsAgencyNotFear() {
        XCTAssertEqual(HepanInviteCopy.emptyCTATitleZh, "邀請好友合盤")
        XCTAssertTrue(HepanInviteCopy.emptyCTABodyZh.contains("接受"))
        XCTAssertTrue(HepanInviteCopy.emptyCTABodyZh.contains("出生資料"))
        for fragment in HepanInviteCopy.bannedFragments {
            XCTAssertFalse(
                HepanInviteCopy.emptyCTABodyZh.contains(fragment),
                "empty body must not contain \(fragment)"
            )
            XCTAssertFalse(HepanInviteCopy.emptyCTATitleZh.contains(fragment))
        }
    }

    func testInviteDeepLinkContainsNoBirthPayload() {
        let link = "\(HepanInviteLink.prefix)abcTOKEN123"
        XCTAssertTrue(HepanInviteLink.isInviteDeepLink(link))
        XCTAssertTrue(HepanInviteLink.payloadContainsNoBirthData(link))
        XCTAssertEqual(HepanInviteLink.token(from: link), "abcTOKEN123")
        XCTAssertEqual(HepanInviteLink.ttlDays, 7)

        let dirty = "northstar://hepan/invite/x?birth_date=1990-01-01"
        XCTAssertFalse(HepanInviteLink.payloadContainsNoBirthData(dirty))
    }

    func testContactsSyncNeverAutoSends() {
        var pref = HepanContactsSyncPreference(optIn: true, autoSendInvites: true)
        XCTAssertTrue(pref.optIn)
        XCTAssertFalse(pref.autoSendInvites)
        pref = .default
        XCTAssertFalse(pref.optIn)
        XCTAssertFalse(pref.autoSendInvites)
        XCTAssertEqual(HepanInviteCopy.contactsNeverAutoZh.contains("不會自動"), true)
    }

    func testInviteDTOCodingKeys() throws {
        let json = """
        {
          "token": "tok_abc",
          "deep_link": "northstar://hepan/invite/tok_abc",
          "status": "pending",
          "created_at": "2026-10-26T16:00:00Z",
          "expires_at": "2026-11-02T16:00:00Z",
          "inviter_id": "11111111-1111-1111-1111-111111111111",
          "message_zh": "對方接受後，才會一起看合盤節奏。"
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(HepanInviteDTO.self, from: json)
        XCTAssertEqual(decoded.token, "tok_abc")
        XCTAssertTrue(decoded.deepLink.hasPrefix(HepanInviteLink.prefix))
        XCTAssertEqual(decoded.status, "pending")
        XCTAssertNil(decoded.acceptedBy)
    }

    func testFriendsBundleDecodesOutgoingInvites() throws {
        let json = """
        {
          "me": null,
          "friends": [],
          "pending_incoming": [],
          "pending_outgoing_invites": [],
          "free_friend_limit": 1,
          "is_premium": false,
          "contacts_sync": {"opt_in": false, "auto_send_invites": false}
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(FriendsBundleDTO.self, from: json)
        XCTAssertEqual(decoded.freeFriendLimit, 1)
        XCTAssertTrue(decoded.pendingOutgoingInvites.isEmpty)
        XCTAssertFalse(decoded.contactsSync.optIn)
        XCTAssertFalse(decoded.contactsSync.autoSendInvites)
    }

    func testAnalyticsEventsOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.hepanInviteSent.rawValue, "hepan_invite_sent")
        XCTAssertEqual(AnalyticsEvent.hepanInviteAccepted.rawValue, "hepan_invite_accepted")
        XCTAssertEqual(AnalyticsEvent.hepanInviteExpired.rawValue, "hepan_invite_expired")
        XCTAssertEqual(AnalyticsEvent.hepanRevokeOpened.rawValue, "hepan_revoke_opened")
        XCTAssertEqual(AnalyticsEvent.hepanRevokeConfirmed.rawValue, "hepan_revoke_confirmed")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanInviteSent))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanInviteAccepted))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanInviteExpired))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanRevokeOpened))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanRevokeConfirmed))
    }

    func testExpiredCopyIsQuietNoGuilt() {
        XCTAssertEqual(HepanInviteCopy.expiredQuietZh, "邀請已過期，可重新發送。")
        XCTAssertFalse(HepanInviteCopy.expiredQuietZh.contains("錯過"))
        XCTAssertFalse(HepanInviteCopy.expiredQuietZh.contains("趕緊"))
        XCTAssertFalse(HepanInviteCopy.containsBannedFragment(HepanInviteCopy.expiredQuietZh))
    }
}
