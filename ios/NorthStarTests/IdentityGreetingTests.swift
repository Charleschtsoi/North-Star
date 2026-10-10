import XCTest
@testable import NorthStar

/// NS-63 — Identity greeting (日主·命宮 personal welcome) acceptance coverage.
final class IdentityGreetingTests: XCTestCase {

    // MARK: - AC: Format 「早安，壬水 · 紫微天府」 + daypart variants

    func testProductSpecMorningDualIdentityFormat() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Hong_Kong")!
        let morning = calendar.date(from: DateComponents(year: 2026, month: 10, day: 10, hour: 8))!
        let model = IdentityGreetingModel.resolve(
            identity: sampleDualIdentity(),
            date: morning,
            calendar: calendar
        )
        XCTAssertEqual(model.lineZh, IdentityGreetingModel.productSpecExampleZh)
        XCTAssertEqual(model.lineZh, "早安，壬水 · 紫微天府")
        XCTAssertEqual(model.daypart, .morning)
    }

    func testDaypartVariantsMorningAfternoonEvening() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Hong_Kong")!
        let identity = sampleDualIdentity()

        let morning = calendar.date(from: DateComponents(year: 2026, month: 10, day: 10, hour: 7))!
        XCTAssertEqual(
            IdentityGreetingModel.resolve(identity: identity, date: morning, calendar: calendar).daypart,
            .morning
        )
        XCTAssertTrue(
            IdentityGreetingModel.resolve(identity: identity, date: morning, calendar: calendar)
                .lineZh.hasPrefix("早安")
        )

        let afternoon = calendar.date(from: DateComponents(year: 2026, month: 10, day: 10, hour: 14))!
        let afternoonModel = IdentityGreetingModel.resolve(
            identity: identity,
            date: afternoon,
            calendar: calendar
        )
        XCTAssertEqual(afternoonModel.daypart, .afternoon)
        XCTAssertEqual(afternoonModel.lineZh, "午安，壬水 · 紫微天府")

        let evening = calendar.date(from: DateComponents(year: 2026, month: 10, day: 10, hour: 21))!
        let eveningModel = IdentityGreetingModel.resolve(
            identity: identity,
            date: evening,
            calendar: calendar
        )
        XCTAssertEqual(eveningModel.daypart, .evening)
        XCTAssertEqual(eveningModel.lineZh, "晚安，壬水 · 紫微天府")

        // Hour 4 → evening (pre-dawn)
        XCTAssertEqual(IdentityGreetingDaypart.resolve(hour: 4), .evening)
        XCTAssertEqual(IdentityGreetingDaypart.resolve(hour: 11), .morning)
        XCTAssertEqual(IdentityGreetingDaypart.resolve(hour: 12), .afternoon)
        XCTAssertEqual(IdentityGreetingDaypart.resolve(hour: 17), .afternoon)
        XCTAssertEqual(IdentityGreetingDaypart.resolve(hour: 18), .evening)
    }

    // MARK: - AC: Falls back gracefully if only one system ready

    func testFallbackBaziOnlyOmitsMingPlaceholder() {
        let baziOnly = DualIdentitySummary(
            dayMaster: "壬水",
            mingGongStars: [],
            summary: "壬水 · 命宮",
            hasMingGongStars: false,
            birthFingerprint: nil
        )
        let fragment = IdentityGreetingModel.identityFragment(identity: baziOnly)
        XCTAssertEqual(fragment, "壬水")
        XCTAssertFalse(fragment?.contains("命宮") == true)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Hong_Kong")!
        let morning = calendar.date(from: DateComponents(year: 2026, month: 10, day: 10, hour: 9))!
        let line = IdentityGreetingModel.resolve(
            identity: baziOnly,
            date: morning,
            calendar: calendar
        ).lineZh
        XCTAssertEqual(line, "早安，壬水")
    }

    func testFallbackZiweiOnlyUsesMingStars() {
        let fragment = IdentityGreetingModel.identityFragment(
            identity: nil,
            dayMaster: "",
            mingGongStars: ["紫微", "天府"]
        )
        XCTAssertEqual(fragment, "紫微天府")

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Hong_Kong")!
        let afternoon = calendar.date(from: DateComponents(year: 2026, month: 10, day: 10, hour: 15))!
        let line = IdentityGreetingModel.resolve(
            identity: nil,
            dayMaster: nil,
            mingGongStars: ["紫微", "天府"],
            date: afternoon,
            calendar: calendar
        ).lineZh
        XCTAssertEqual(line, "午安，紫微天府")
    }

    func testFallbackNeitherShowsDaypartOnly() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Hong_Kong")!
        let evening = calendar.date(from: DateComponents(year: 2026, month: 10, day: 10, hour: 22))!
        let model = IdentityGreetingModel.resolve(
            identity: nil,
            date: evening,
            calendar: calendar
        )
        XCTAssertNil(model.identityFragment)
        XCTAssertEqual(model.lineZh, "晚安")
        XCTAssertEqual(model.lineEn, "Good evening")
    }

    // MARK: - AC: Localization keys for 繁中 / EN

    func testLocalizationKeysCoverDaypartsAndFormats() {
        for key in IdentityGreetingKeys.all {
            let zh = IdentityGreetingL10n.string(key, language: .zhHant)
            let en = IdentityGreetingL10n.string(key, language: .en)
            XCTAssertFalse(zh.isEmpty, "missing zh for \(key)")
            XCTAssertFalse(en.isEmpty, "missing en for \(key)")
            XCTAssertNotEqual(zh, key)
        }
        XCTAssertEqual(
            IdentityGreetingL10n.string(IdentityGreetingKeys.daypartMorning, language: .zhHant),
            "早安"
        )
        XCTAssertEqual(
            IdentityGreetingL10n.string(IdentityGreetingKeys.daypartMorning, language: .en),
            "Good morning"
        )
        XCTAssertEqual(
            IdentityGreetingDaypart.morning.localizationKey,
            IdentityGreetingKeys.daypartMorning
        )
    }

    func testEnglishDisplayLine() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Hong_Kong")!
        let morning = calendar.date(from: DateComponents(year: 2026, month: 10, day: 10, hour: 8))!
        let model = IdentityGreetingModel.resolve(
            identity: sampleDualIdentity(),
            date: morning,
            calendar: calendar
        )
        XCTAssertEqual(model.lineEn, "Good morning, 壬水 · 紫微天府")
        XCTAssertEqual(
            model.displayLine(language: .en),
            "Good morning, 壬水 · 紫微天府"
        )
    }

    // MARK: - AC: Reusable on Home, Daily, Profile

    func testReusableSurfacesIncludeHomeDailyProfile() {
        let surfaces = Set(IdentityGreetingModel.reusableSurfaces)
        XCTAssertEqual(surfaces, Set(["home", "daily", "profile"]))
    }

    // MARK: - AC: Motion is one-shot ink-fade (no loops) — source contract

    func testInkFadeIsOneShotInViewSource() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let viewURL = root
            .appendingPathComponent("NorthStar")
            .appendingPathComponent("Views")
            .appendingPathComponent("IdentityGreetingView.swift")
        let source = try String(contentsOf: viewURL, encoding: .utf8)
        XCTAssertTrue(source.contains("easeOut(duration: 0.7)"))
        XCTAssertTrue(source.contains("inkVisible"))
        XCTAssertFalse(source.contains("repeatForever"))
        XCTAssertFalse(source.contains("TimelineView"))
    }

    // MARK: - Helpers

    private func sampleDualIdentity() -> DualIdentitySummary {
        DualIdentitySummary(
            dayMaster: "壬水",
            mingGongStars: ["紫微", "天府"],
            summary: "壬水 · 紫微天府",
            hasMingGongStars: true,
            birthFingerprint: nil
        )
    }
}
