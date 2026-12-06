import XCTest
@testable import NorthStar

/// NS-131 — Stories share composition 「只帶一句」 meter-off default.
@MainActor
final class DailyShareCompositionTests: XCTestCase {
    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    // MARK: - Default = sentence-first; meters / 忌 hidden

    func testDefaultCompositionIsSentenceFirstWithoutWeather() {
        let payload = DailyShareComposition.resolve(
            headline: "今天先別急著說服別人",
            identityLine: "壬水 · 紫微天府",
            includeWeatherBand: false,
            guidance: sampleGuidance()
        )
        XCTAssertNotNil(payload)
        XCTAssertEqual(payload?.sentence, "今天先別急著說服別人")
        XCTAssertEqual(payload?.identityLine, "壬水 · 紫微天府")
        XCTAssertNil(payload?.weatherLabel)
        XCTAssertFalse(payload?.hasWeatherBand ?? true)
        XCTAssertEqual(payload?.templateID, "sentence_first")
    }

    func testDefaultRasterBlobHidesMetersAndJi() {
        let payload = DailyShareComposition.resolve(
            headline: "把注意力收回來",
            identityLine: "壬水 · 紫微天府",
            includeWeatherBand: false,
            guidance: sampleGuidance()
        )!
        let blob = DailyShareComposition.rasterizedTextBlob(from: payload)
        XCTAssertTrue(DailyShareComposition.defaultRasterHidesMetersAndJi(blob))
        XCTAssertFalse(blob.contains("今日可選"))
        XCTAssertFalse(blob.contains("今日緩一緩"))
        XCTAssertFalse(blob.contains("%"))
        // Not a full meter dump
        XCTAssertFalse(
            blob.contains("事業") && blob.contains("感情")
                && blob.contains("體力") && blob.contains("心情")
        )
    }

    // MARK: - Optional weather band (off by default)

    func testWeatherToggleAddsSingleAgencyBand() {
        let payload = DailyShareComposition.resolve(
            headline: "今天先別急著說服別人",
            identityLine: "壬水 · 紫微天府",
            includeWeatherBand: true,
            guidance: sampleGuidance(focus: "並肩"),
            focusOverrideID: nil
        )
        XCTAssertNotNil(payload)
        XCTAssertTrue(payload?.hasWeatherBand ?? false)
        let label = payload?.weatherLabel ?? ""
        XCTAssertTrue(label.contains("感情"))
        XCTAssertTrue(label.contains("·"))
        XCTAssertFalse(label.contains("%"))
        XCTAssertFalse(label.contains("大吉"))
        XCTAssertFalse(label.contains("大凶"))
    }

    func testWeatherBandRespectsFocusLensOverride() {
        let payload = DailyShareComposition.resolve(
            headline: "今天先別急著說服別人",
            identityLine: nil,
            includeWeatherBand: true,
            guidance: sampleGuidance(focus: "並肩"),
            focusOverrideID: "career"
        )
        XCTAssertEqual(payload?.weatherLabel?.prefix(2), "事業")
    }

    // MARK: - Ban list

    func testBanListRejectsMedicalFinancialFOMOAndPII() {
        for banned in [
            "保證獲利", "治病", "會死", "再不看會", "分享才能解鎖",
            "算命師預約", "birth_date", "大凶", "beichen.app/premium",
        ] {
            XCTAssertTrue(
                DailyShareComposition.containsBannedFragment(banned),
                "expected ban for \(banned)"
            )
        }
        XCTAssertNil(
            DailyShareComposition.resolve(
                headline: "再不看會錯過今日",
                includeWeatherBand: false
            )
        )
        XCTAssertNil(
            DailyShareComposition.sanitizeOptionalIdentity("生日 1992-07-18")
        )
    }

    func testNoShareToUnlockOrStreakGuiltChrome() {
        for frag in DailyShareComposition.SoftCopy.noGuiltFragments {
            XCTAssertTrue(DailyShareComposition.containsGuiltChrome(frag))
        }
        XCTAssertFalse(
            DailyShareComposition.containsGuiltChrome(
                DailyShareComposition.SoftCopy.storiesCaptionZh
            )
        )
        XCTAssertEqual(
            DailyShareComposition.SoftCopy.weatherToggleZh,
            "附上今日氣象"
        )
    }

    // MARK: - Share card request mapping

    func testShareCardRequestMapsSentenceFirst() {
        let payload = DailyShareComposition.Payload(
            identityLine: "壬水 · 紫微天府",
            sentence: "今天先別急",
            weatherLabel: nil,
            includeWeatherBand: false
        )
        let req = DailyShareComposition.shareCardRequest(
            displayName: "阿明",
            payload: payload
        )
        XCTAssertEqual(req.headline, "今天先別急")
        XCTAssertEqual(req.body, "")
        XCTAssertEqual(req.weatherLabel, "")
        XCTAssertEqual(req.identityLine, "壬水 · 紫微天府")
        XCTAssertEqual(req.cardKind, "daily")
        XCTAssertTrue(ShareCardService.assertNoPII(in: req))
    }

    // MARK: - Analytics outside coreFunnel

    func testAnalyticsEventsOutsideCoreFunnel() {
        XCTAssertEqual(
            AnalyticsEvent.dailyStoriesShareRender.rawValue,
            "daily_stories_share_render"
        )
        XCTAssertEqual(
            AnalyticsEvent.dailyStoriesShareMeterOptIn.rawValue,
            "daily_stories_share_meter_opt_in"
        )
        XCTAssertFalse(
            AnalyticsEvent.coreFunnel.contains(.dailyStoriesShareRender)
        )
        XCTAssertFalse(
            AnalyticsEvent.coreFunnel.contains(.dailyStoriesShareMeterOptIn)
        )

        AnalyticsService.shared.trackDailyStoriesShareRender(
            hasIdentity: true,
            hasWeatherBand: false
        )
        AnalyticsService.shared.trackDailyStoriesShareMeterOptIn()
        XCTAssertEqual(memory.count(of: .dailyStoriesShareRender), 1)
        XCTAssertEqual(memory.count(of: .dailyStoriesShareMeterOptIn), 1)
        let rendered = memory.events.first { $0.event == .dailyStoriesShareRender }
        XCTAssertEqual(rendered?.properties["template"], "sentence_first")
        XCTAssertEqual(rendered?.properties["has_weather_band"], "false")
    }

    // MARK: - Local fallback canvas still 9:16

    func testLocalFallbackRendersSentenceFirstCanvas() {
        let service = ShareCardService(
            apiClient: APIClient(baseURL: URL(string: "http://127.0.0.1:9")!)
        )
        let payload = DailyShareComposition.Payload(
            identityLine: "壬水 · 紫微天府",
            sentence: "今天先別急",
            weatherLabel: nil,
            includeWeatherBand: false
        )
        let req = DailyShareComposition.shareCardRequest(
            displayName: "阿明",
            payload: payload
        )
        let image = service.renderLocalFallback(request: req)
        XCTAssertEqual(Int(image.size.width), 1080)
        XCTAssertEqual(Int(image.size.height), 1920)
    }

    // MARK: - Fixtures

    private func sampleGuidance(focus: String = "定位") -> DailyGuidance {
        DailyGuidance(
            headline: "今天先別急著說服別人",
            body: "選一個方向就好。",
            focus: focus,
            doList: ["寫下界線"],
            dontList: ["越解釋越求認同"],
            categories: [
                .init(id: "career", title: "事業", score: 72, line: "先把草稿寫完。"),
                .init(id: "love", title: "感情", score: 58, line: "把話說短一點。"),
                .init(id: "energy", title: "體力", score: 64, line: "留一點空白。"),
                .init(id: "mood", title: "心情", score: 70, line: "先安頓自己。"),
            ],
            invitation: "你，今天是壬水遇流日甲子。",
            dayMasterLabelZh: "壬水",
            dayPillarLabel: "甲子",
            tenGodZh: "比肩"
        )
    }
}
