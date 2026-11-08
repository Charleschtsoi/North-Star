import XCTest
@testable import NorthStar

/// NS-103 — Phase-1 soft share of 「今日一句」 (system share / copy).
@MainActor
final class DailySoftShareTests: XCTestCase {
    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    // MARK: - Affordance labels

    func testAffordanceLabelsAreClearTraditionalChinese() {
        XCTAssertEqual(DailySoftShare.SoftCopy.shareLabelZh, "分享今日一句")
        XCTAssertEqual(DailySoftShare.SoftCopy.copyLabelZh, "複製")
        XCTAssertFalse(DailySoftShare.SoftCopy.shareLabelZh.isEmpty)
        XCTAssertFalse(DailySoftShare.SoftCopy.copyLabelZh.isEmpty)
        // Not glyph-only — labels are readable prose.
        XCTAssertTrue(DailySoftShare.SoftCopy.shareLabelZh.count >= 4)
    }

    // MARK: - Payload contract

    func testPayloadIdentityOptionalPlusOneSentenceAndSupport() {
        let payload = DailySoftShare.resolve(
            headline: "今天先別急著說服別人",
            body: "力氣先留一點給自己。其餘慢慢來。",
            identityLine: "壬水 · 紫微天府",
            language: .zhHant
        )
        XCTAssertNotNil(payload)
        XCTAssertEqual(payload?.identityLine, "壬水 · 紫微天府")
        XCTAssertEqual(payload?.guidanceSentence, "今天先別急著說服別人")
        XCTAssertEqual(payload?.supportingLine, "力氣先留一點給自己。")
        XCTAssertTrue(payload!.text.contains("壬水 · 紫微天府"))
        XCTAssertTrue(payload!.text.contains("今天先別急著說服別人"))
        XCTAssertFalse(payload!.text.contains("今日可選"))
        XCTAssertFalse(payload!.text.contains("何以如此"))
        XCTAssertFalse(payload!.text.contains("升級星命"))
    }

    func testShareAndCopyUseSameTextContract() {
        let payload = DailySoftShare.resolve(
            headline: "先安頓自己",
            body: "慢半拍也沒關係。",
            identityLine: "庚金 · 天機",
            language: .zhHant
        )!
        let items = DailySoftShare.shareItems(from: payload)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first as? String, payload.text)
    }

    func testEmptyLeadHidesSoftShare() {
        XCTAssertNil(DailySoftShare.resolve(headline: "", body: "something"))
        XCTAssertNil(DailySoftShare.resolve(headline: "   "))
    }

    // MARK: - Ban list

    func testBannedFearAndUpsellRejected() {
        XCTAssertNil(DailySoftShare.resolve(headline: "今日大凶，小心為上"))
        XCTAssertNil(DailySoftShare.resolve(headline: "你再不看就錯過了"))
        XCTAssertNil(DailySoftShare.resolve(headline: "unlock premium now"))
        XCTAssertTrue(DailySoftShare.containsBannedFragment("保證獲利必賺"))
        XCTAssertTrue(DailySoftShare.containsBannedFragment("算命師預約 marketplace"))
        XCTAssertTrue(DailySoftShare.containsExcludedDump("何以如此\n八字依據"))
        XCTAssertTrue(DailySoftShare.containsExcludedDump("今日可選 · 深呼吸"))
        XCTAssertTrue(
            DailySoftShare.containsExcludedDump("事業 80 感情 70 體力 60 心情 50")
        )
    }

    func testNoGuiltChromeInSoftCopy() {
        let blob = [
            DailySoftShare.SoftCopy.shareLabelZh,
            DailySoftShare.SoftCopy.copyLabelZh,
            DailySoftShare.SoftCopy.hintZh,
            DailySoftShare.SoftCopy.sectionTitleZh,
        ].joined()
        XCTAssertFalse(DailySoftShare.containsGuiltChrome(blob))
        XCTAssertTrue(DailySoftShare.containsGuiltChrome("你還沒分享"))
        XCTAssertTrue(DailySoftShare.containsGuiltChrome("share to unlock"))
    }

    // MARK: - Stories handoff

    func testStoriesHandoffNotePointsToNS46Only() {
        XCTAssertTrue(DailySoftShare.storiesHandoffNote.contains("NS-46"))
        XCTAssertTrue(DailySoftShare.storiesHandoffNote.contains("IG Stories"))
        XCTAssertTrue(DailySoftShare.storiesHandoffNote.contains("NS-103"))
        // Soft-share module must not *implement* Stories PNG generation.
        let model = String(contentsOfFileRelative: "Models/DailySoftShare.swift")
        XCTAssertFalse(model.contains("UIImage("))
        XCTAssertFalse(model.contains("func renderStories"))
        XCTAssertFalse(model.contains("ShareCardService("))
        XCTAssertFalse(model.contains("import UIKit"))
    }

    // MARK: - Analytics

    func testAnalyticsEventsOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.dailySoftShareTap.rawValue, "daily_soft_share_tap")
        XCTAssertEqual(AnalyticsEvent.dailySoftShareCopy.rawValue, "daily_soft_share_copy")
        XCTAssertEqual(AnalyticsEvent.dailySoftShareComplete.rawValue, "daily_soft_share_complete")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailySoftShareTap))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailySoftShareCopy))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailySoftShareComplete))

        AnalyticsService.shared.trackDailySoftShareTap(hasIdentity: true)
        AnalyticsService.shared.trackDailySoftShareCopy(hasIdentity: false)
        AnalyticsService.shared.trackDailySoftShareComplete(hasIdentity: true)
        XCTAssertEqual(memory.count(of: .dailySoftShareTap), 1)
        XCTAssertEqual(memory.count(of: .dailySoftShareCopy), 1)
        XCTAssertEqual(memory.count(of: .dailySoftShareComplete), 1)
    }

    // MARK: - Placement / wiring smoke (source)

    func testDailyHomeWiresSoftShareBelowFoldNotInHero() {
        let daily = String(contentsOfFileRelative: "Views/DailyHomeView.swift")
        XCTAssertTrue(daily.contains("DailySoftShareBar"))
        XCTAssertTrue(daily.contains("shareSection"))
        XCTAssertTrue(daily.contains("DailySoftShare.storiesHandoffNote") || daily.contains("NS-46 only"))

        let heroStart = daily.range(of: "private func hero(")!
        let depthStart = daily.range(of: "private func depthBelowFold")!
        let heroBody = daily[heroStart.lowerBound..<depthStart.lowerBound]
        XCTAssertFalse(heroBody.contains("DailySoftShareBar"))
        XCTAssertFalse(heroBody.contains("showShareSheet = true"))

        // Soft share is invoked from below-fold stack.
        let shareCall = daily.range(of: "shareSection(profile, guidance: guidance)")!
        let depthRange = daily.range(of: "private func depthBelowFold")!
        XCTAssertGreaterThan(shareCall.lowerBound, depthRange.lowerBound)

        // Never auto-prompt on ritual complete.
        XCTAssertFalse(daily.contains("showShareSheet = true"))
        XCTAssertFalse(daily.contains("autoShare"))
    }

    func testSoftShareBarHasLabeledActionsAndActivitySheet() {
        let view = String(contentsOfFileRelative: "Views/DailySoftShareBar.swift")
        XCTAssertTrue(view.contains("分享今日一句") || view.contains("shareLabelZh"))
        XCTAssertTrue(view.contains("ActivityShareSheet"))
        XCTAssertTrue(view.contains("UIPasteboard"))
        XCTAssertTrue(view.contains("dailySoftShare.share"))
        XCTAssertTrue(view.contains("dailySoftShare.copy"))
        // Sheet only after tap — starts false.
        XCTAssertTrue(view.contains("@State private var showShareSheet = false"))
    }
}

private extension String {
    /// Load a NorthStar source file relative to the app target folder (test helper).
    init(contentsOfFileRelative relative: String) {
        let candidates = [
            URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent() // NorthStarTests
                .deletingLastPathComponent() // ios
                .appendingPathComponent("NorthStar")
                .appendingPathComponent(relative),
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("ios/NorthStar")
                .appendingPathComponent(relative),
        ]
        for url in candidates {
            if let text = try? String(contentsOf: url, encoding: .utf8) {
                self = text
                return
            }
        }
        self = ""
    }
}
