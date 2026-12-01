import XCTest
@testable import NorthStar

/// NS-126 — optional real-world morning cue stack 「接在…之後」.
final class MorningStackCueTests: XCTestCase {

    private var defaults: UserDefaults!
    private var suite: String!

    override func setUp() {
        super.setUp()
        suite = "northstar.tests.morningStackCue.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        if let suite {
            defaults?.removePersistentDomain(forName: suite)
        }
        defaults = nil
        suite = nil
        super.tearDown()
    }

    // MARK: - AC: presets + free-text ≤12; default unset

    func testPresetsAndDefaultUnset() {
        XCTAssertEqual(MorningStackCuePreset.allCases.count, 4)
        XCTAssertEqual(
            MorningStackCuePreset.allCases.map(\.chipLabelZh),
            ["喝完水後", "咖啡後", "出門前", "梳洗後"]
        )
        XCTAssertNil(MorningStackCue.load(defaults: defaults))
        XCTAssertFalse(MorningStackCue.isSet(defaults: defaults))
    }

    func testFreeTextCappedAtTwelve() {
        let long = "一二三四五六七八九十一二三"
        XCTAssertEqual(long.count, 13)
        let stored = MorningStackCue.set(long, defaults: defaults)
        XCTAssertEqual(stored?.count, 12)
        XCTAssertEqual(MorningStackCue.load(defaults: defaults)?.count, 12)
    }

    func testPresetPersistsStem() {
        _ = MorningStackCue.setPreset(.afterCoffee, defaults: defaults)
        XCTAssertEqual(MorningStackCue.load(defaults: defaults), "咖啡")
        XCTAssertEqual(
            MorningStackCue.homeLineZh(cue: "咖啡"),
            "接在咖啡之後 · 今日指引"
        )
        XCTAssertFalse(MorningStackCue.homeLineZh(cue: "咖啡").contains("你必須"))
        XCTAssertFalse(MorningStackCue.homeLineZh(cue: "咖啡").contains("別忘了連續"))
    }

    // MARK: - AC: Home line only when set

    func testHomeLineNilWhenUnset() {
        XCTAssertNil(MorningStackCue.homeLine(cue: nil))
        XCTAssertNil(MorningStackCue.homeLine(cue: ""))
        XCTAssertNotNil(MorningStackCue.homeLine(cue: "咖啡", language: .zhHant))
        XCTAssertTrue(
            MorningStackCue.homeLine(cue: "咖啡", language: .en)?.contains("After") == true
        )
    }

    func testClearRemovesCueImmediately() {
        _ = MorningStackCue.setPreset(.afterWater, defaults: defaults)
        XCTAssertTrue(MorningStackCue.isSet(defaults: defaults))
        MorningStackCue.clear(defaults: defaults)
        XCTAssertNil(MorningStackCue.load(defaults: defaults))
        XCTAssertNil(MorningStackCue.homeLine(cue: MorningStackCue.load(defaults: defaults)))
    }

    // MARK: - AC: not a push / streak

    func testCueIndependentOfPushCadenceKeys() {
        // Storage key must not collide with NS-87 morning reminder minutes.
        XCTAssertEqual(MorningStackCue.storageKey, "morning_stack_cue")
        XCTAssertFalse(MorningStackCue.storageKey.contains("reminder"))
        XCTAssertFalse(MorningStackCue.storageKey.contains("quiet"))
        for fragment in MorningStackCue.bannedCopyFragments {
            XCTAssertFalse(
                MorningStackCue.Copy.sheetBodyZh.contains(fragment),
                "banned \(fragment)"
            )
            XCTAssertFalse(
                MorningStackCue.Copy.settingsSubtitleZh.contains(fragment),
                "banned \(fragment)"
            )
        }
    }

    // MARK: - AC: soft offer after ≥1 complete; dismissible

    func testOfferRequiresEverCompletedAndUnset() {
        XCTAssertFalse(
            MorningStackCue.shouldOffer(
                everCompleted: false,
                cueSet: false,
                offerDismissed: false,
                offerShown: false
            )
        )
        XCTAssertTrue(
            MorningStackCue.shouldOffer(
                everCompleted: true,
                cueSet: false,
                offerDismissed: false,
                offerShown: false
            )
        )
        XCTAssertFalse(
            MorningStackCue.shouldOffer(
                everCompleted: true,
                cueSet: true,
                offerDismissed: false,
                offerShown: false
            )
        )
        XCTAssertFalse(
            MorningStackCue.shouldOffer(
                everCompleted: true,
                cueSet: false,
                offerDismissed: true,
                offerShown: true
            )
        )
    }

    func testDismissOfferSealsAutomaticPath() {
        XCTAssertTrue(
            MorningStackCue.evaluateOffer(ritualCompleteToday: true, defaults: defaults)
        )
        MorningStackCue.dismissOffer(defaults: defaults)
        XCTAssertFalse(
            MorningStackCue.evaluateOffer(ritualCompleteToday: true, defaults: defaults)
        )
        // Settings can still set a cue after dismiss.
        _ = MorningStackCue.setPreset(.afterGrooming, defaults: defaults)
        XCTAssertEqual(MorningStackCue.load(defaults: defaults), "梳洗")
    }

    func testOfferNotShownTwice() {
        XCTAssertTrue(
            MorningStackCue.evaluateOffer(ritualCompleteToday: true, defaults: defaults)
        )
        MorningStackCue.markOfferShown(defaults: defaults)
        XCTAssertFalse(
            MorningStackCue.evaluateOffer(ritualCompleteToday: true, defaults: defaults)
        )
    }

    // MARK: - AC: analytics privacy for free-text

    func testAnalyticsPropsNeverIncludeRawCustomCue() {
        let custom = "通勤路上"
        let props = MorningStackCue.analyticsProps(cue: custom, surface: "home")
        XCTAssertEqual(props["source"], "custom")
        XCTAssertEqual(props["cue_len"], "4")
        XCTAssertEqual(props["cue_hash"], MorningStackCue.shortHash(custom))
        XCTAssertFalse(props.values.contains(custom))

        let preset = MorningStackCue.analyticsProps(cue: "咖啡", surface: "settings")
        XCTAssertEqual(preset["source"], "preset")
        XCTAssertEqual(preset["preset"], "咖啡")
        XCTAssertNil(preset["cue_hash"])
    }

    func testStorageKeyMatchesSuggestedApproach() {
        XCTAssertEqual(MorningStackCue.storageKey, "morning_stack_cue")
        XCTAssertEqual(MorningStackCue.Copy.settingsTitleZh, "晨間儀式")
        XCTAssertEqual(MorningStackCue.Copy.sheetDismissZh, "先不用")
    }
}
