import XCTest
@testable import NorthStar

/// NS-91 — 合盤 relationship lens (友情 default · agency switch).
@MainActor
final class HepanRelationshipLensTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var store: HepanLensPreferenceStore!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        store = HepanLensPreferenceStore(defaults: UserDefaults(suiteName: "hepan.lens.tests")!)
        store.clear(for: "friend-1")
        store.clear(for: "friend-2")
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
        store = nil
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

    // MARK: - AC: segmented lens 友情 default / 愛情 / 事業夥伴

    func testSegmentOrderIsFriendshipLoveCareer() {
        XCTAssertEqual(
            HepanRelationshipLens.segmentOrder.map(\.rawValue),
            ["友情", "愛情", "事業夥伴"]
        )
        XCTAssertEqual(HepanRelationshipLens.default, .friendship)
    }

    func testLabelsAreTraditionalChinesePrimary() {
        XCTAssertEqual(HepanRelationshipLens.friendship.labelZh, "友情")
        XCTAssertEqual(HepanRelationshipLens.love.labelZh, "愛情")
        XCTAssertEqual(HepanRelationshipLens.career.labelZh, "事業夥伴")
        XCTAssertEqual(
            HepanRelationshipLensL10n.string(HepanRelationshipLensKeys.controlLabel),
            "關係鏡頭"
        )
        XCTAssertEqual(
            HepanRelationshipLens.friendship.label(language: .en),
            "Friendship"
        )
    }

    // MARK: - AC: switch updates headline, factors, prompts (same payload)

    func testSwitchingLensUpdatesHeadlineAndFactorsWithoutNewScores() {
        let compare = sampleCompare(bazi: 72, ziwei: 68)
        let friend = HepanLensPresentation.make(
            compare: compare,
            lens: .friendship,
            friendUsername: "alice"
        )
        let love = HepanLensPresentation.make(
            compare: compare,
            lens: .love,
            friendUsername: "alice"
        )
        let career = HepanLensPresentation.make(
            compare: compare,
            lens: .career,
            friendUsername: "alice"
        )

        XCTAssertTrue(friend.headlineZh.contains("友情"))
        XCTAssertTrue(friend.headlineZh.contains("相處節奏"))
        XCTAssertEqual(friend.lensScore, 71)
        XCTAssertTrue(friend.factorLinesZh.contains { $0.contains("交友") || $0.contains("福德") })

        XCTAssertTrue(love.headlineZh.contains("愛情") || love.headlineZh.contains("可練習的溝通"))
        XCTAssertEqual(love.lensScore, 70)
        XCTAssertTrue(love.factorLinesZh.contains { $0.contains("夫妻宮") || $0.contains("感情") })

        XCTAssertTrue(career.headlineZh.contains("事業"))
        XCTAssertEqual(career.lensScore, 69)
        XCTAssertTrue(career.factorLinesZh.contains { $0.contains("官祿") || $0.contains("助力") })

        // Underlying dual scores unchanged across lenses.
        XCTAssertEqual(compare.baziScore, 72)
        XCTAssertEqual(compare.ziweiScore, 68)
    }

    func testSwitchingLensRetargetsConversationPrompts() {
        let compare = sampleCompare()
        let friendBundle = HepanConversationPromptLibrary.resolve(
            compare: compare,
            friendId: "friend-1",
            friendUsername: "alice",
            lens: .friendship
        )
        let loveBundle = HepanConversationPromptLibrary.resolve(
            compare: compare,
            friendId: "friend-1",
            friendUsername: "alice",
            lens: .love
        )
        XCTAssertEqual(friendBundle.category, "友情")
        XCTAssertEqual(loveBundle.category, "愛情")
        XCTAssertNotEqual(friendBundle.id, loveBundle.id)
        XCTAssertTrue(friendBundle.prompts.contains { $0.textZh.contains("友情") || $0.anchor == "category" })
        XCTAssertTrue(loveBundle.prompts.contains { $0.textZh.contains("愛情") || $0.textZh.contains("可練習的溝通") })
    }

    func testPreferenceStoreDefaultsToFriendshipAndRemembers() {
        XCTAssertEqual(store.lens(for: "friend-1"), .friendship)
        store.setLens(.career, for: "friend-1")
        XCTAssertEqual(store.lens(for: "friend-1"), .career)
        // Other friends stay at default.
        XCTAssertEqual(store.lens(for: "friend-2"), .friendship)
    }

    // MARK: - AC: non-judgmental copy banks

    func testCopyBanksBanJudgmentAndPreferAgency() {
        for fragment in ["不合婚", "大凶", "不宜往來"] {
            XCTAssertTrue(
                HepanRelationshipLensCopy.bannedJudgmentFragments.contains(fragment)
            )
            XCTAssertTrue(
                HepanConversationPromptLibrary.bannedRankingFragments.contains(fragment)
            )
        }
        for preferred in HepanRelationshipLensCopy.preferredAgencyFragments {
            XCTAssertTrue(["相處節奏", "可練習的溝通"].contains(preferred))
        }

        let presentation = HepanLensPresentation.make(
            compare: sampleCompare(),
            lens: .love,
            friendUsername: "bob"
        )
        XCTAssertFalse(HepanRelationshipLensCopy.containsBannedJudgment(presentation.headlineZh))
        for line in presentation.factorLinesZh {
            XCTAssertFalse(HepanRelationshipLensCopy.containsBannedJudgment(line), line)
        }
        XCTAssertTrue(
            presentation.headlineZh.contains("可練習的溝通")
                || presentation.factorLinesZh.contains { $0.contains("可練習的溝通") || $0.contains("相處節奏") }
        )
    }

    // MARK: - AC: Home / empty / push never rank by romance

    func testHomeEmptyPushSurfacesAvoidRomanceRanking() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let paths = [
            "NorthStar/Views/ChartHomeView.swift",
            "NorthStar/Views/HepanInviteEmptyState.swift",
            "NorthStar/Views/MorningRitualCTA.swift",
            "NorthStar/Services/PushNotificationService.swift",
            "NorthStar/Services/DailyReminderScheduler.swift",
        ]
        let banned = [
            "romance score",
            "愛情分數排名",
            "不合婚",
            "不宜往來",
            "最差配對",
            "bad match",
        ]
        for rel in paths {
            let text = try String(
                contentsOf: root.appendingPathComponent(rel),
                encoding: .utf8
            )
            let lowered = text.lowercased()
            for fragment in banned {
                XCTAssertFalse(
                    lowered.contains(fragment.lowercased()),
                    "\(rel) contains romance-ranking fragment \(fragment)"
                )
            }
        }

        // Friend list shows username / permission — not romance scores.
        let match = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/MatchHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(match.contains("HepanRelationshipLensControl"))
        XCTAssertTrue(match.contains("applyLens"))
        XCTAssertFalse(match.contains("sorted(by: { $0.romance"))
        XCTAssertFalse(match.contains("rankFriendsByLove"))
    }

    // MARK: - Analytics

    func testAnalyticsHepanLensViewAndSwitch() {
        AnalyticsService.shared.trackHepanLensView(lens: "友情", friendId: "f1")
        AnalyticsService.shared.trackHepanLensSwitch(lens: "愛情", friendId: "f1")
        XCTAssertEqual(memory.events.count, 2)
        XCTAssertEqual(memory.events[0].name, AnalyticsEvent.hepanLensView.rawValue)
        XCTAssertEqual(memory.events[0].properties["lens"], "友情")
        XCTAssertEqual(memory.events[1].name, AnalyticsEvent.hepanLensSwitch.rawValue)
        XCTAssertEqual(memory.events[1].properties["lens"], "愛情")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanLensView))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanLensSwitch))
    }

    func testMatchHomeWiresLensControlAndAnalytics() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let match = try String(
            contentsOf: root.appendingPathComponent("NorthStar/Views/MatchHomeView.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(match.contains("HepanRelationshipLensControl"))
        XCTAssertTrue(match.contains("trackHepanLensView"))
        XCTAssertTrue(match.contains("trackHepanLensSwitch"))
        XCTAssertTrue(match.contains("hepan.lens.control") || match.contains("hepan.lens.detail"))
        XCTAssertTrue(match.contains("HepanLensPreferenceStore"))
    }
}
