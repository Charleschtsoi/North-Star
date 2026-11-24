import XCTest
@testable import NorthStar

/// NS-119 — 合盤 mutual visibility scope (摘要 default · full 命盤 opt-in).
@MainActor
final class HepanVisibilityScopeTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    private func sampleFriend(
        myOptIn: Bool = false,
        theirOptIn: Bool = false,
        scope: String? = nil
    ) -> FriendListItemDTO {
        let my = ChartSharePermissionsDTO(
            shareSummary: true,
            shareBazi: false,
            shareZiwei: false,
            fullChartOptIn: myOptIn
        )
        let theirs = ChartSharePermissionsDTO(
            shareSummary: true,
            shareBazi: false,
            shareZiwei: false,
            fullChartOptIn: theirOptIn
        )
        let resolved = scope ?? HepanVisibilityScope.resolve(
            myOptIn: myOptIn,
            theirOptIn: theirOptIn
        ).rawValue
        return FriendListItemDTO(
            userId: "u-friend",
            username: "friend_a",
            displayName: nil,
            status: "accepted",
            method: "invite",
            myPermissions: my,
            theirPermissions: theirs,
            canCompare: true,
            visibilityScope: resolved,
            myFullChartOptIn: myOptIn,
            theirFullChartOptIn: theirOptIn,
            canViewFullChart: resolved == "mutual_full"
        )
    }

    // MARK: - AC: default = 摘要

    func testDefaultScopeIsSummaryOnly() {
        XCTAssertEqual(
            HepanVisibilityScope.resolve(myOptIn: false, theirOptIn: false),
            .summary
        )
        let friend = sampleFriend()
        XCTAssertEqual(HepanVisibilityScope.from(friend: friend), .summary)
        XCTAssertFalse(friend.canViewFullChart)
        XCTAssertTrue(friend.canCompare)
        XCTAssertEqual(
            HepanVisibilityScope.SoftCopy.summaryLabelZh,
            "合盤摘要"
        )
        XCTAssertTrue(
            HepanVisibilityScope.SoftCopy.summaryExplainZh.contains("看不到你的完整命盤")
        )
    }

    // MARK: - AC: mutual opt-in; pending one-sided

    func testPendingAndMutualOptIn() {
        XCTAssertEqual(
            HepanVisibilityScope.resolve(myOptIn: true, theirOptIn: false),
            .pendingFull
        )
        XCTAssertEqual(
            HepanVisibilityScope.resolve(myOptIn: false, theirOptIn: true),
            .pendingFull
        )
        XCTAssertEqual(
            HepanVisibilityScope.resolve(myOptIn: true, theirOptIn: true),
            .mutualFull
        )
        let pending = sampleFriend(myOptIn: true, theirOptIn: false)
        XCTAssertEqual(HepanVisibilityScope.from(friend: pending), .pendingFull)
        XCTAssertFalse(pending.canViewFullChart)
        let mutual = sampleFriend(myOptIn: true, theirOptIn: true)
        XCTAssertEqual(HepanVisibilityScope.from(friend: mutual), .mutualFull)
        XCTAssertTrue(mutual.canViewFullChart)
    }

    // MARK: - AC: soft copy / birth privacy / reversible

    func testSoftCopyAndBirthHiddenAndReversible() {
        XCTAssertEqual(
            HepanVisibilityScope.SoftCopy.fullToggleZh,
            "互相可見命盤"
        )
        XCTAssertTrue(
            HepanVisibilityScope.SoftCopy.fullExplainZh.contains("可隨時關閉")
        )
        XCTAssertTrue(
            HepanVisibilityScope.SoftCopy.birthHiddenZh.contains("生辰")
        )
        XCTAssertEqual(
            HepanVisibilityScope.SoftCopy.revokeFullZh,
            "改回只看摘要"
        )
        XCTAssertTrue(
            HepanVisibilityScope.SoftCopy.freeSummaryNoteZh.contains("免費合盤")
        )
        // Ban surveillance framing in soft copy.
        let copies = [
            HepanVisibilityScope.SoftCopy.summaryExplainZh,
            HepanVisibilityScope.SoftCopy.fullExplainZh,
            HepanVisibilityScope.SoftCopy.pendingMineZh,
            HepanVisibilityScope.SoftCopy.mutualZh,
        ]
        for text in copies {
            for banned in HepanVisibilityScope.bannedFragments {
                XCTAssertFalse(
                    text.localizedCaseInsensitiveContains(banned),
                    "banned \(banned) in \(text)"
                )
            }
        }
    }

    // MARK: - AC: DTO coding for visibility fields

    func testFriendListItemVisibilityCoding() throws {
        let json = """
        {
          "user_id": "abc",
          "username": "north",
          "status": "accepted",
          "method": "invite",
          "my_permissions": {
            "share_summary": true,
            "share_bazi": false,
            "share_ziwei": false,
            "full_chart_opt_in": true
          },
          "their_permissions": {
            "share_summary": true,
            "share_bazi": false,
            "share_ziwei": false,
            "full_chart_opt_in": false
          },
          "can_compare": true,
          "visibility_scope": "pending_full",
          "my_full_chart_opt_in": true,
          "their_full_chart_opt_in": false,
          "can_view_full_chart": false
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(FriendListItemDTO.self, from: json)
        XCTAssertEqual(decoded.visibilityScope, "pending_full")
        XCTAssertTrue(decoded.myFullChartOptIn)
        XCTAssertFalse(decoded.theirFullChartOptIn)
        XCTAssertFalse(decoded.canViewFullChart)
        XCTAssertTrue(decoded.myPermissions.fullChartOptIn)
        XCTAssertEqual(HepanVisibilityScope.from(friend: decoded), .pendingFull)
    }

    // MARK: - AC: analytics outside coreFunnel

    func testVisibilityAnalyticsOutsideCoreFunnel() {
        AnalyticsService.shared.trackHepanVisibilityDefaultView(
            friendId: "f1",
            scope: "summary"
        )
        AnalyticsService.shared.trackHepanVisibilityOptInPending(friendId: "f1")
        AnalyticsService.shared.trackHepanVisibilityMutualEnabled(friendId: "f1")
        AnalyticsService.shared.trackHepanVisibilityRevoked(friendId: "f1")

        XCTAssertEqual(memory.count(of: .hepanVisibilityDefaultView), 1)
        XCTAssertEqual(memory.count(of: .hepanVisibilityOptInPending), 1)
        XCTAssertEqual(memory.count(of: .hepanVisibilityMutualEnabled), 1)
        XCTAssertEqual(memory.count(of: .hepanVisibilityRevoked), 1)
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanVisibilityDefaultView))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanVisibilityOptInPending))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanVisibilityMutualEnabled))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanVisibilityRevoked))
        XCTAssertEqual(
            AnalyticsEvent.hepanVisibilityDefaultView.rawValue,
            "hepan_visibility_default_view"
        )
        XCTAssertEqual(
            AnalyticsEvent.hepanVisibilityOptInPending.rawValue,
            "hepan_visibility_opt_in_pending"
        )
        XCTAssertEqual(
            AnalyticsEvent.hepanVisibilityMutualEnabled.rawValue,
            "hepan_visibility_mutual_enabled"
        )
        XCTAssertEqual(
            AnalyticsEvent.hepanVisibilityRevoked.rawValue,
            "hepan_visibility_revoked"
        )
    }
}
