import XCTest
@testable import NorthStar

/// NS-67 — 合盤 relationship conversation starters.
@MainActor
final class HepanConversationPromptTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    private func sampleCompare(
        bazi: Int = 72,
        ziwei: Int = 68,
        category: String = "友情"
    ) -> CompatibilityCompareDTO {
        CompatibilityCompareDTO(
            overallScore: (bazi + ziwei) / 2,
            baziScore: bazi,
            ziweiScore: ziwei,
            category: category,
            categoryScore: (bazi + ziwei) / 2,
            categories: ["愛情": 70, "友情": 71, "事業夥伴": 69],
            categoryLabels: ["愛情", "友情", "事業夥伴"],
            summaryZh: "八字 \(bazi) · 紫微 \(ziwei)"
        )
    }

    // MARK: - AC: 今日可聊 grounded in dual overlap

    func testBundleTitleIsJinRiKeLiao() {
        XCTAssertEqual(HepanConversationPromptBundle.titleZh, "今日可聊")
        XCTAssertEqual(
            HepanConversationPromptL10n.string(HepanConversationPromptKeys.title),
            "今日可聊"
        )
    }

    func testResolveReturnsOneOrTwoNonJudgmentalPrompts() {
        let bundle = HepanConversationPromptLibrary.resolve(
            compare: sampleCompare(bazi: 80, ziwei: 60),
            friendId: "friend-1",
            friendUsername: "alice",
            dayMasterStem: "壬",
            mingGongStars: ["紫微"]
        )
        XCTAssertFalse(bundle.prompts.isEmpty)
        XCTAssertLessThanOrEqual(bundle.prompts.count, 2)
        XCTAssertEqual(bundle.friendUsername, "alice")
        for prompt in bundle.prompts {
            XCTAssertFalse(prompt.textZh.isEmpty)
            XCTAssertFalse(
                HepanConversationPromptLibrary.containsBannedRankingLanguage(prompt.textZh),
                "prompt ranked friend: \(prompt.textZh)"
            )
        }
        // Dual grounding — bazi lead when bazi >> ziwei.
        XCTAssertTrue(bundle.prompts.contains { $0.anchor == "bazi" || $0.anchor == "category" })
    }

    func testBalancedScoresUseDualAnchor() {
        let bundle = HepanConversationPromptLibrary.resolve(
            compare: sampleCompare(bazi: 70, ziwei: 72),
            friendId: "f2",
            friendUsername: "bob"
        )
        XCTAssertTrue(bundle.prompts.contains { $0.anchor == "dual" || $0.anchor == "category" })
    }

    func testMatchHomeWiresHepanPromptCard() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let match = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/MatchHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(match.contains("HepanConversationPromptCard"))
        XCTAssertTrue(match.contains("HepanConversationPromptLibrary.resolve"))
        XCTAssertTrue(match.contains("trackHepanPromptView"))
        XCTAssertTrue(match.contains("trackHepanPromptShare"))
        XCTAssertTrue(match.contains("hepanPrompt.card"))
    }

    // MARK: - AC: No bad-match ranking on push/home

    func testBannedRankingFragmentsDocumented() {
        XCTAssertTrue(
            HepanConversationPromptLibrary.bannedRankingFragments.contains("壞配")
        )
        XCTAssertTrue(
            HepanConversationPromptLibrary.bannedRankingFragments.contains("bad match")
        )
        XCTAssertTrue(
            HepanConversationPromptLibrary.containsBannedRankingLanguage("這是壞配朋友")
        )
        XCTAssertFalse(
            HepanConversationPromptLibrary.containsBannedRankingLanguage("適合聊聊最近在忙什麼")
        )
    }

    func testHomeAndPushSurfacesAvoidBadMatchRanking() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let paths = [
            "NorthStar/Views/ChartHomeView.swift",
            "NorthStar/Views/MorningRitualCTA.swift",
            "NorthStar/Services/PushNotificationService.swift",
            "NorthStar/Services/DailyReminderScheduler.swift",
        ]
        for rel in paths {
            let text = try String(
                contentsOf: root.appendingPathComponent(rel),
                encoding: .utf8
            )
            for fragment in HepanConversationPromptLibrary.bannedRankingFragments {
                XCTAssertFalse(
                    text.localizedCaseInsensitiveContains(fragment),
                    "\(rel) must not contain ranking fragment \(fragment)"
                )
            }
        }
    }

    // MARK: - AC: Share sheet can include prompt text

    func testShareTextIncludesPromptsWithoutScores() {
        let bundle = HepanConversationPromptLibrary.resolve(
            compare: sampleCompare(),
            friendId: "f3",
            friendUsername: "cara"
        )
        let share = bundle.shareText
        XCTAssertTrue(share.contains("今日可聊"))
        XCTAssertTrue(share.contains("@cara"))
        XCTAssertTrue(share.contains(bundle.prompts[0].textZh))
        XCTAssertFalse(share.contains("overall"))
        XCTAssertFalse(share.contains("分數太低"))
        // Optional share CTA exists on the card.
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let card = try! String(
            contentsOf: root.appendingPathComponent(
                "NorthStar/Views/HepanConversationPromptCard.swift"
            ),
            encoding: .utf8
        )
        XCTAssertTrue(card.contains("ActivityShareSheet"))
        XCTAssertTrue(card.contains("bundle.shareText"))
        XCTAssertTrue(card.contains("hepanPrompt.share"))
    }

    // MARK: - AC: Analytics

    func testAnalyticsHepanPromptViewAndShare() {
        AnalyticsService.shared.trackHepanPromptView(
            friendId: "f9",
            category: "友情",
            dayKey: "2026-10-14"
        )
        AnalyticsService.shared.trackHepanPromptShare(
            friendId: "f9",
            category: "友情",
            dayKey: "2026-10-14"
        )
        XCTAssertEqual(memory.count(of: .hepanPromptView), 1)
        XCTAssertEqual(memory.count(of: .hepanPromptShare), 1)
        XCTAssertEqual(AnalyticsEvent.hepanPromptView.rawValue, "hepan_prompt_view")
        XCTAssertEqual(AnalyticsEvent.hepanPromptShare.rawValue, "hepan_prompt_share")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanPromptView))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanPromptShare))
    }
}
