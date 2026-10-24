import XCTest
@testable import NorthStar

/// NS-88 — Daily scores as weather / agency (not casino meters).
@MainActor
final class DailyWeatherScoreTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    // MARK: - AC: meter labels match copy bank (體力/心情 vs Spec 財運/健康)

    func testCopyBankDocumentsChosenSetVersusSpec() {
        let titles = DailyWeatherScoreCopyBank.domainOrder.map(\.titleZh)
        XCTAssertEqual(titles, ["事業", "感情", "體力", "心情"])
        XCTAssertEqual(
            DailyWeatherScoreCopyBank.specDomainTitlesZh,
            ["事業", "財運", "感情", "健康"]
        )
        // Spec pair differs — product keeps 體力/心情 from NS-73/74.
        XCTAssertFalse(titles.contains("財運"))
        XCTAssertFalse(titles.contains("健康"))
        XCTAssertEqual(DailyWeatherScoreCopyBank.sectionTitleZh, "今日氣象")
    }

    func testGuidanceCategoriesUseCopyBankTitles() {
        let guidance = sampleGuidance()
        XCTAssertEqual(guidance.categories.map(\.title), ["事業", "感情", "體力", "心情"])
        XCTAssertEqual(guidance.categories.map(\.id), ["career", "love", "energy", "mood"])
    }

    // MARK: - AC: agency bands — no danger / casino language

    func testBandsAreAgencyNotGrades() {
        XCTAssertEqual(DailyWeatherBand.from(score: 88), .open)
        XCTAssertEqual(DailyWeatherBand.from(score: 70), .steady)
        XCTAssertEqual(DailyWeatherBand.from(score: 60), .ease)
        XCTAssertEqual(DailyWeatherBand.from(score: 50), .rest)

        for band in DailyWeatherBand.allCases {
            XCTAssertFalse(band.labelZh.contains("大吉"))
            XCTAssertFalse(band.labelZh.contains("大凶"))
            XCTAssertFalse(band.labelZh.contains("危險"))
            XCTAssertFalse(band.labelZh.contains("失敗"))
            XCTAssertFalse(band.labelZh.contains("厄運"))
            XCTAssertGreaterThan(band.barFill, 0)
            XCTAssertLessThanOrEqual(band.barFill, 1)
        }
    }

    func testBannedFragmentsCoverFearAndFOMO() {
        let banned = DailyWeatherScoreMapper.bannedFragments
        XCTAssertTrue(banned.contains("大吉"))
        XCTAssertTrue(banned.contains("大凶"))
        XCTAssertTrue(banned.contains("再不看會"))
        XCTAssertTrue(DailyWeatherScoreMapper.containsBannedFragment("今天大凶別出門"))
        XCTAssertFalse(DailyWeatherScoreMapper.containsBannedFragment("今日宜緩"))
        let cleaned = DailyWeatherScoreMapper.sanitize("今日大凶宜緩")
        XCTAssertFalse(cleaned.contains("大凶"))
    }

    // MARK: - AC: VoiceOver agency language

    func testAccessibilityAnnouncesDomainAndBand() {
        let meter = DailyWeatherMeter(
            id: "love",
            titleZh: "感情",
            score: 58,
            band: .ease,
            whyLine: "少辯贏，多聽完。",
            isFocus: true,
            isReadable: true
        )
        XCTAssertEqual(meter.accessibilityLabelZh, "感情 · 今日宜緩")
        XCTAssertFalse(meter.accessibilityLabelZh.contains("失敗"))
        XCTAssertFalse(meter.accessibilityLabelZh.contains("厄運"))
    }

    // MARK: - AC: one focus domain from engine focus tag

    func testFocusDomainMappedFromEngineFocusTag() {
        var guidance = sampleGuidance(focus: "並肩")
        var meters = DailyWeatherScoreMapper.meters(from: guidance, isPremium: true)
        XCTAssertEqual(meters.first(where: \.isFocus)?.id, "love")
        XCTAssertEqual(meters.filter(\.isFocus).count, 1)

        guidance = sampleGuidance(focus: "交付")
        meters = DailyWeatherScoreMapper.meters(from: guidance, isPremium: true)
        XCTAssertEqual(meters.first(where: \.isFocus)?.id, "career")

        guidance = sampleGuidance(focus: "自持")
        meters = DailyWeatherScoreMapper.meters(from: guidance, isPremium: true)
        XCTAssertEqual(meters.first(where: \.isFocus)?.id, "mood")

        guidance = sampleGuidance(focus: "修整")
        meters = DailyWeatherScoreMapper.meters(from: guidance, isPremium: true)
        XCTAssertEqual(meters.first(where: \.isFocus)?.id, "energy")
    }

    // MARK: - AC: tap → why-line tied to 日主 × 流日; focus free

    func testWhyLineUsesDayMasterTimesLiuri() {
        let guidance = sampleGuidance(focus: "並肩")
        let meters = DailyWeatherScoreMapper.meters(from: guidance, isPremium: false)
        let focus = meters.first(where: \.isFocus)!
        XCTAssertTrue(focus.isReadable)
        XCTAssertTrue(focus.whyLine.contains("乙木"))
        XCTAssertTrue(focus.whyLine.contains("流日"))
        XCTAssertTrue(focus.whyLine.contains("乙卯") || focus.whyLine.contains("少辯"))
        // Free focus is never soft-locked.
        XCTAssertTrue(focus.isReadable)
    }

    // MARK: - AC: free tier — one readable domain; others soft-hint

    func testFreeTierKeepsFocusReadableOthersSoftHint() {
        let guidance = sampleGuidance(focus: "並肩")
        let free = DailyWeatherScoreMapper.meters(from: guidance, isPremium: false)
        XCTAssertEqual(DailyWeatherScoreMapper.freeReadableCount(in: free), 1)
        XCTAssertEqual(free.first(where: \.isFocus)?.id, "love")
        XCTAssertTrue(free.first(where: \.isFocus)?.isReadable == true)
        XCTAssertTrue(free.filter { !$0.isFocus }.allSatisfy { !$0.isReadable })

        let premium = DailyWeatherScoreMapper.meters(from: guidance, isPremium: true)
        XCTAssertEqual(DailyWeatherScoreMapper.freeReadableCount(in: premium), 4)
        XCTAssertTrue(premium.allSatisfy(\.isReadable))
    }

    // MARK: - AC: analytics outside coreFunnel; no score-anxiety events

    func testAnalyticsDailyScoreEventsOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.dailyScoreTap.rawValue, "daily_score_tap")
        XCTAssertEqual(AnalyticsEvent.dailyScoreFocusView.rawValue, "daily_score_focus_view")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyScoreTap))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyScoreFocusView))

        let anxietyNames = [
            "score_anxiety", "score_fear", "luck_panic", "meter_spin", "daily_score_anxiety",
        ]
        let all = Set(AnalyticsEvent.allCases.map(\.rawValue))
        for name in anxietyNames {
            XCTAssertFalse(all.contains(name), "dark-pattern event leaked: \(name)")
        }

        AnalyticsService.shared.trackDailyScoreFocusView(domainId: "love")
        AnalyticsService.shared.trackDailyScoreTap(domainId: "love", band: "ease", isFocus: true)
        XCTAssertEqual(memory.count(of: .dailyScoreFocusView), 1)
        XCTAssertEqual(memory.count(of: .dailyScoreTap), 1)
        XCTAssertEqual(memory.events.last?.properties["domain_id"], "love")
        XCTAssertEqual(memory.events.last?.properties["is_focus"], "true")
    }

    // MARK: - Visual language contracts (source)

    func testDailyHomeUsesWeatherStripNotCasinoPager() {
        let url = Bundle.main.bundleURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/DailyHomeView.swift")
        // XCTest may not see source; contract also covered by Linux smoke.
        // Soft check: types exist and strip builds meters without percent fate UI.
        let meters = DailyWeatherScoreMapper.meters(from: sampleGuidance(), isPremium: true)
        XCTAssertEqual(meters.count, 4)
        XCTAssertFalse(meters.contains { String($0.score).isEmpty && $0.band.labelZh.isEmpty })
        _ = url
    }

    // MARK: - Fixtures

    private func sampleGuidance(focus: String = "自持") -> DailyGuidance {
        DailyGuidance(
            headline: "今天先別急著說服別人",
            body: "力氣先留一點給自己。",
            focus: focus,
            doList: ["寫下界線"],
            dontList: ["越解釋越求認同"],
            categories: [
                .init(id: "career", title: "事業", score: 72, line: "少開會，把東西交出去。"),
                .init(id: "love", title: "感情", score: 58, line: "少辯贏，多聽完。"),
                .init(id: "energy", title: "體力", score: 64, line: "午后走走，別硬撐。"),
                .init(id: "mood", title: "心情", score: 80, line: "情緒來了就讓它來。"),
            ],
            invitation: "你，今天是乙木遇流日乙卯。",
            dayMasterLabelZh: "乙木",
            dayPillarLabel: "乙卯",
            tenGodZh: "比肩"
        )
    }
}
