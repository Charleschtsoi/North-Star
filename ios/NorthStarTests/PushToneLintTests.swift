import XCTest
@testable import NorthStar

/// NS-157 — Push 「語氣守門」 lock-screen tone lint.
final class PushToneLintTests: XCTestCase {
    func testPassFixturesMeetAllowlistAndLint() {
        XCTAssertGreaterThanOrEqual(PushToneLint.passFixturesZh.count, 15)
        for line in PushToneLint.passFixturesZh {
            let result = PushToneLint.lint(line)
            XCTAssertTrue(result.ok, "expected pass: \(line) hits=\(result.hits)")
            XCTAssertTrue(
                result.matchesAllowlist || PushToneLint.matchesAllowlist(line),
                "allowlist cue missing: \(line)"
            )
        }
    }

    func testFailFixturesIncludeToxicParaphrases() {
        XCTAssertGreaterThanOrEqual(PushToneLint.failFixturesZh.count, 10)
        for line in PushToneLint.failFixturesZh {
            let result = PushToneLint.lint(line)
            XCTAssertFalse(result.ok, "expected fail: \(line)")
            XCTAssertFalse(result.hits.isEmpty)
        }
    }

    func testBanClassesCoverStoryAcceptance() {
        XCTAssertFalse(PushToneLint.lint("你話太多").ok)
        XCTAssertEqual(PushToneLint.lint("你話太多").primaryClass, .secondPersonInsult)
        XCTAssertEqual(PushToneLint.lint("你又拖拖拉拉").primaryClass, .shameGuilt)
        XCTAssertEqual(PushToneLint.lint("快分手——他不愛你").primaryClass, .relationshipSabotage)
        let medical = PushToneLint.lint("必定患病今天會生病")
        XCTAssertTrue(medical.hits.contains { $0.banClass == .medicalFinancial })
        let doom = PushToneLint.lint("你注定倒霉躲不掉")
        XCTAssertTrue(doom.hits.contains { $0.banClass == .doom })
        let casino = PushToneLint.lint("紅警報倒數")
        XCTAssertTrue(casino.hits.contains { $0.banClass == .casinoUrgency })
    }

    func testGateRewritesOrFallsBackNeverSendsFailingString() {
        let toxic = "you talk too much and you're failing"
        let gated = PushToneLint.gate(
            toxic,
            dayKey: "2027-01-01",
            dayMaster: "壬水",
            liuriPalace: "遷移"
        )
        XCTAssertFalse(PushToneLint.lint(toxic).ok)
        XCTAssertTrue(PushToneLint.lint(gated.body).ok, gated.body)
        XCTAssertTrue(
            gated.resolution == .rewrite || gated.resolution == .fallback,
            gated.resolution.rawValue
        )
        XCTAssertTrue(gated.analyticsEvents.contains(PushToneLint.failEvent))
        XCTAssertFalse(gated.body.localizedCaseInsensitiveContains("failing"))
        XCTAssertFalse(gated.body.contains("你話太多"))
    }

    func testDatedFallbackStablePerDayKey() {
        let a = PushToneLint.datedFallback(dayKey: "2027-01-01")
        let b = PushToneLint.datedFallback(dayKey: "2027-01-01")
        let c = PushToneLint.datedFallback(dayKey: "2027-01-02")
        XCTAssertEqual(a, b)
        XCTAssertTrue(PushToneLint.lint(a).ok)
        // Different days may collide; just ensure both are safe agency lines.
        XCTAssertTrue(PushToneLint.lint(c).ok)
    }

    func testBuilderAppliesToneGateForLocalComposer() {
        let payload = PushPayloadBuilder.buildMorning(
            jinYiJu: "你很可悲，你就是問題",
            dayMaster: "甲木",
            dayKey: "2027-01-01",
            liuriPalace: "命宮"
        )
        XCTAssertTrue(PushToneLint.lint(payload.body).ok)
        XCTAssertFalse(PushPayloadBuilder.containsBanned(payload.body))
        XCTAssertNotEqual(payload.toneResolution, "pass")
        XCTAssertFalse(payload.toneAnalyticsEvents.isEmpty)
        XCTAssertEqual(payload.userInfo["payload_source"], "jin_yi_ju")
    }

    func testNS101MarketingBansStillEnforced() {
        let banned = [
            "升級解鎖完整運勢",
            "unlock your chart",
            "打開才看得到",
            "連續打卡斷簽",
            "今天大凶",
        ]
        for line in banned {
            XCTAssertTrue(PushPayloadBuilder.containsBanned(line), line)
            let payload = PushPayloadBuilder.buildMorning(
                jinYiJu: line,
                dayKey: "2027-01-01"
            )
            XCTAssertFalse(PushPayloadBuilder.containsBanned(payload.body), payload.body)
            XCTAssertTrue(PushToneLint.lint(payload.body).ok, payload.body)
        }
    }

    func testPassiveInterruptionUnchanged() {
        XCTAssertEqual(PushInterruptionPolicy.defaultGuidance, .passive)
        XCTAssertTrue(PushInterruptionPolicy.bannedForGuidance.contains(.timeSensitive))
        XCTAssertTrue(PushInterruptionPolicy.bannedForGuidance.contains(.critical))
        let level = PushInterruptionPolicy.level(category: PushCadenceSettings.categoryId, slot: "morning")
        XCTAssertEqual(level, .passive)
    }

    func testAnalyticsEventsOutsideCoreFunnel() {
        XCTAssertEqual(AnalyticsEvent.pushToneLintFail.rawValue, "push_tone_lint_fail")
        XCTAssertEqual(AnalyticsEvent.pushToneLintRewrite.rawValue, "push_tone_lint_rewrite")
        XCTAssertEqual(AnalyticsEvent.pushToneLintFallback.rawValue, "push_tone_lint_fallback")
        XCTAssertEqual(AnalyticsEvent.pushToneLintFallbackAlert.rawValue, "push_tone_lint_fallback_alert")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushToneLintFail))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushToneLintFallback))
        XCTAssertEqual(AnalyticsEvent.pushToneLintFail.titleZh, "語氣守門未過")
        XCTAssertEqual(AnalyticsEvent.pushToneLintFallback.titleZh, "語氣守門後備句")
    }

    func testHardDayInAppStillAllowedSeparately() {
        // NS-144 hard-day composition is in-app; lock-screen gate stays gentler.
        XCTAssertEqual(HardDaySignal.SoftCopy.weatherLabelZh, "難日天氣")
        XCTAssertTrue(HardDaySignal.containsBannedFragment("今天大凶"))
        let lock = PushToneLint.gate("今天大凶，你注定倒霉", dayKey: "2027-01-01")
        XCTAssertTrue(PushToneLint.lint(lock.body).ok)
        XCTAssertFalse(lock.body.contains("大凶"))
        XCTAssertFalse(lock.body.contains("注定"))
    }
}
