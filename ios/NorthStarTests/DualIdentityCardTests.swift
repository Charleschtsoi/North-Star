import XCTest
@testable import NorthStar

/// NS-26 — 雙盤 summary identity card acceptance coverage.
final class DualIdentityCardTests: XCTestCase {

    // MARK: - Shows e.g. 「壬水 · 紫微天府」

    func testProductSpecExampleFormat() {
        XCTAssertEqual(DualIdentitySummary.productSpecExample, "壬水 · 紫微天府")
    }

    func testFormatJoinsMingGongStarsLikeBackendDualEngine() {
        // engine/dual.py: ming_label = "".join(ming_stars)
        XCTAssertEqual(
            DualIdentitySummary.format(dayMaster: "壬水", mingGongStars: ["紫微", "天府"]),
            "壬水 · 紫微天府"
        )
        XCTAssertEqual(
            DualIdentitySummary.format(dayMaster: "庚金", mingGongStars: ["紫微"]),
            "庚金 · 紫微"
        )
        XCTAssertEqual(
            DualIdentitySummary.format(dayMaster: "乙木", mingGongStars: []),
            "乙木 · 命宮"
        )
    }

    func testResolveFromDualChartUsesServerSummary() throws {
        let chart = try decodeSampleChart(
            dayMaster: "壬水",
            mingStars: ["紫微", "天府"],
            summary: "壬水 · 紫微天府"
        )
        let identity = DualIdentitySummary.resolve(chart: chart, natal: nil, profile: nil)
        XCTAssertEqual(identity?.summary, "壬水 · 紫微天府")
        XCTAssertEqual(identity?.dayMaster, "壬水")
        XCTAssertEqual(identity?.mingGongStars, ["紫微", "天府"])
        XCTAssertEqual(identity?.hasMingGongStars, true)
    }

    func testResolveOfflineUsesDayMasterWithMingPlaceholder() {
        let natal = NatalBaZiCaster.cast(
            year: 1992,
            month: 7,
            day: 18,
            hour: 14,
            minute: 5,
            latitude: 22.3193,
            longitude: 114.1694,
            timezoneName: "Asia/Hong_Kong",
            gender: "male"
        )
        XCTAssertNotNil(natal)
        let identity = DualIdentitySummary.resolve(chart: nil, natal: natal, profile: nil)
        XCTAssertEqual(identity?.dayMaster, "乙木")
        XCTAssertEqual(identity?.summary, "乙木 · 命宮")
        XCTAssertEqual(identity?.hasMingGongStars, false)
        // Offline natal identitySummary stays on dual format (NS-26).
        XCTAssertEqual(natal?.identitySummary, "乙木 · 命宮")
    }

    // MARK: - Always visible at top of 命盤 tab

    func testChartTabIsFirstSoIdentityCardSitsOnLandingSurface() {
        // 命盤 is tab 0 — identity card lives on ChartHomeView which is always the charts tab root.
        XCTAssertEqual(AppTab.charts.rawValue, 0)
        XCTAssertEqual(AppTab.charts.titleZh, "命盤")
    }

    func testResolveReturnsIdentityWheneverNatalOrChartExists() throws {
        let chart = try decodeSampleChart(
            dayMaster: "庚金",
            mingStars: ["紫微"],
            summary: "庚金 · 紫微"
        )
        XCTAssertNotNil(DualIdentitySummary.resolve(chart: chart, natal: nil, profile: nil))

        let natal = NatalBaZi(
            yearLabel: "壬申",
            monthLabel: "丁未",
            dayLabel: "乙未",
            hourLabel: "癸未",
            dayMasterStem: "乙",
            dayMasterElementZh: "木",
            dayMasterLabelZh: "乙木",
            identitySummary: "乙木 · 命宮",
            approximatedTime: false,
            algorithm: "test"
        )
        XCTAssertNotNil(DualIdentitySummary.resolve(chart: nil, natal: natal, profile: nil))
        XCTAssertNil(DualIdentitySummary.resolve(chart: nil, natal: nil, profile: nil))
    }

    // MARK: - Updates when birth data changes

    func testBirthFingerprintChangesWhenHourChanges() {
        let profile = LocalUserProfile(
            displayName: "Alex",
            gender: "male",
            birthYear: 1992,
            birthMonth: 7,
            birthDay: 18,
            birthHour: 14,
            birthMinute: 5,
            latitude: 22.3193,
            longitude: 114.1694,
            timezoneName: "Asia/Hong_Kong"
        )
        let before = DualIdentitySummary.birthFingerprint(for: profile)
        profile.birthHour = 2
        let after = DualIdentitySummary.birthFingerprint(for: profile)
        XCTAssertNotEqual(before, after)
    }

    @MainActor
    func testInvalidateClearsStaleChartSoIdentityReResolvesFromNewBirth() throws {
        let env = AppEnvironment(
            stage: .dev,
            apiBaseURL: URL(string: "http://127.0.0.1:9")!
        )
        let profile = LocalUserProfile(
            displayName: "Alex",
            gender: "male",
            birthYear: 1992,
            birthMonth: 7,
            birthDay: 18,
            birthHour: 14,
            birthMinute: 5,
            latitude: 22.3193,
            longitude: 114.1694,
            timezoneName: "Asia/Hong_Kong"
        )
        let stale = try decodeSampleChart(
            dayMaster: "壬水",
            mingStars: ["紫微", "天府"],
            summary: "壬水 · 紫微天府"
        )
        env.chart = stale
        profile.cachedChartJSON = try JSONEncoder().encode(stale)

        // Birth change (定盤) — drop stale dual identity.
        profile.birthHour = 2
        env.invalidateCachedDualChart(on: profile)

        XCTAssertNil(env.chart)
        XCTAssertNil(profile.cachedChartJSON)

        let identity = DualIdentitySummary.resolve(
            chart: env.chart,
            natal: NatalBaZiCaster.resolve(for: profile, cachedChart: env.chart),
            profile: profile
        )
        // Offline re-cast from new hour — not the stale 「壬水 · 紫微天府」.
        XCTAssertNotEqual(identity?.summary, "壬水 · 紫微天府")
        XCTAssertEqual(identity?.hasMingGongStars, false)
        XCTAssertEqual(identity?.dayMaster.isEmpty, false)
    }

    @MainActor
    func testResolvePrefersFreshChartIdentityAfterSync() throws {
        let chart = try decodeSampleChart(
            dayMaster: "乙木",
            mingStars: ["天機"],
            summary: "乙木 · 天機"
        )
        let profile = LocalUserProfile(
            birthYear: 1992,
            birthMonth: 7,
            birthDay: 18,
            birthHour: 14,
            birthMinute: 5,
            latitude: 22.3193,
            longitude: 114.1694,
            timezoneName: "Asia/Hong_Kong"
        )
        let identity = DualIdentitySummary.resolve(chart: chart, natal: nil, profile: profile)
        XCTAssertEqual(identity?.summary, "乙木 · 天機")
        XCTAssertEqual(identity?.birthFingerprint, DualIdentitySummary.birthFingerprint(for: profile))
    }

    // MARK: - Helpers

    private func decodeSampleChart(
        dayMaster: String,
        mingStars: [String],
        summary: String
    ) throws -> DualChartResponse {
        let starsJSON = mingStars.map { "\"\($0)\"" }.joined(separator: ", ")
        let json = """
        {
          "version": 1,
          "schema": "dual_chart",
          "identity": {
            "day_master": "\(dayMaster)",
            "ming_gong_stars": [\(starsJSON)],
            "summary": "\(summary)",
            "gender_zh": "男",
            "wuxing_ju": "木三局"
          },
          "bazi": {
            "labels": {"year": "壬申", "month": "丁未", "day": "乙未", "hour": "癸未"},
            "day_master": {"stem": "乙", "element_zh": "木", "label_zh": "乙木"}
          },
          "ziwei": {
            "ming_gong_stars": [\(starsJSON)],
            "palaces": [
              {
                "index": 0,
                "name": "命宮",
                "branch": "寅",
                "is_life": true,
                "is_body": false,
                "stars": [{"name_zh": "天機", "class": "major", "sihua": null}]
              }
            ]
          }
        }
        """.data(using: .utf8)!
        return try JSONDecoder().decode(DualChartResponse.self, from: json)
    }
}
