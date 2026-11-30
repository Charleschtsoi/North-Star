import XCTest
@testable import NorthStar

/// NS-125 — widget glance-mode preference (face picker).
final class WidgetGlanceModeTests: XCTestCase {

    private var defaults: UserDefaults!
    private var store: WidgetDailyStore!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: "northstar.tests.widgetGlance.\(UUID().uuidString)")
        store = WidgetDailyStore(defaults: defaults)
        defaults.removeObject(forKey: WidgetGlanceMode.storageKey)
    }

    override func tearDown() {
        store.clear()
        defaults.removePersistentDomain(forName: defaults.suiteName ?? "")
        defaults = nil
        store = nil
        super.tearDown()
    }

    // MARK: - Three modes + default

    func testExactlyThreeModesDefaultTodayLine() {
        XCTAssertEqual(WidgetGlanceMode.allCases.count, 3)
        XCTAssertEqual(WidgetGlanceMode.default, .todayLine)
        XCTAssertEqual(WidgetGlanceMode.todayLine.labelZh, "今日一句")
        XCTAssertEqual(WidgetGlanceMode.identity.labelZh, "日主·命宮")
        XCTAssertEqual(WidgetGlanceMode.readPrefer.labelZh, "已收到優先")
        XCTAssertFalse(WidgetGlanceMode.todayLine.labelEn.isEmpty)
        XCTAssertEqual(WidgetGlanceMode.resolve(nil), .todayLine)
        XCTAssertEqual(WidgetGlanceMode.resolve("bogus"), .todayLine)
    }

    func testPreferencePersistsInAppGroup() {
        WidgetGlanceModeSettings.save(.identity, defaults: defaults)
        XCTAssertEqual(WidgetGlanceModeSettings.load(defaults: defaults), .identity)
        WidgetGlanceModeSettings.save(.readPrefer, defaults: defaults)
        XCTAssertEqual(WidgetGlanceModeSettings.load(defaults: defaults), .readPrefer)
    }

    // MARK: - Payload glance_mode + day-bound still holds

    func testPayloadEncodesGlanceModeSnakeKey() throws {
        let today = WidgetDailyStore.calendarDay(for: .now)
        let payload = WidgetDailyPayload(
            calendarDay: today,
            identity: "壬水 · 紫微天府",
            oneLiner: "今天先安頓自己。",
            yiJiHeadline: nil,
            scoreCategories: [],
            isPremium: false,
            publishedAt: "2026-11-30T08:00:00Z",
            isRead: false,
            glanceMode: .identity
        )
        let data = try JSONEncoder().encode(payload)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["glance_mode"] as? String, "identity")
        XCTAssertNotNil(json["calendarDay"])
        XCTAssertNotNil(json["isRead"])

        let decoded = try JSONDecoder().decode(WidgetDailyPayload.self, from: data)
        XCTAssertEqual(decoded.glanceMode, .identity)
    }

    // MARK: - Mode × face matrix

    func testTodayLineShowsTeaserEvenWhenRead() {
        let today = WidgetDailyStore.calendarDay(for: .now)
        let payload = WidgetDailyPayload(
            calendarDay: today,
            identity: "壬水 · 紫微天府",
            oneLiner: "今天先安頓自己。",
            yiJiHeadline: nil,
            scoreCategories: [],
            isPremium: false,
            publishedAt: "2026-11-30T08:00:00Z",
            isRead: true,
            glanceMode: .todayLine
        )
        let face = WidgetDailyBridge.resolveFace(payload: payload, glanceMode: .todayLine)
        XCTAssertEqual(face.kind, .fresh)
        XCTAssertEqual(face.oneLiner, "今天先安頓自己。")
        XCTAssertNotEqual(face.oneLiner, WidgetDailyCopy.readCompleteOneLinerZh)
    }

    func testIdentityOnlyOmitsGuidanceParagraph() {
        let today = WidgetDailyStore.calendarDay(for: .now)
        let payload = WidgetDailyPayload(
            calendarDay: today,
            identity: "壬水 · 紫微天府",
            oneLiner: "這句不該當主文出現。",
            yiJiHeadline: "宜忌也不該出現",
            scoreCategories: [
                .init(id: "career", title: "事業", score: 80),
            ],
            isPremium: true,
            publishedAt: "2026-11-30T08:00:00Z",
            isRead: false,
            glanceMode: .identity
        )
        let face = WidgetDailyBridge.resolveFace(payload: payload, glanceMode: .identity)
        XCTAssertEqual(face.kind, .identityOnly)
        XCTAssertEqual(face.identity, "壬水 · 紫微天府")
        XCTAssertFalse(face.oneLiner.contains("這句不該"))
        XCTAssertFalse(face.oneLiner.contains("宜忌"))
        // Optional date crumb only.
        XCTAssertTrue(face.oneLiner.contains(".") || face.oneLiner.contains("-") || face.calendarDay == today)
    }

    func testReadPreferShowsCompleteWhenReadElseTeaser() {
        let today = WidgetDailyStore.calendarDay(for: .now)
        let unread = WidgetDailyPayload(
            calendarDay: today,
            identity: "壬水 · 紫微天府",
            oneLiner: "今天先安頓自己。",
            yiJiHeadline: nil,
            scoreCategories: [],
            isPremium: false,
            publishedAt: "2026-11-30T08:00:00Z",
            isRead: false,
            glanceMode: .readPrefer
        )
        XCTAssertEqual(
            WidgetDailyBridge.resolveFace(payload: unread, glanceMode: .readPrefer).kind,
            .fresh
        )

        let read = WidgetDailyPayload(
            calendarDay: today,
            identity: "壬水 · 紫微天府",
            oneLiner: "今天先安頓自己。",
            yiJiHeadline: nil,
            scoreCategories: [],
            isPremium: false,
            publishedAt: "2026-11-30T08:00:00Z",
            isRead: true,
            glanceMode: .readPrefer
        )
        let face = WidgetDailyBridge.resolveFace(payload: read, glanceMode: .readPrefer)
        XCTAssertEqual(face.kind, .readComplete)
        XCTAssertEqual(face.oneLiner, WidgetDailyCopy.readCompleteOneLinerZh)
    }

    func testPauseWinsOverGlanceMode() {
        let today = WidgetDailyStore.calendarDay(for: .now)
        let paused = WidgetDailyPayload(
            calendarDay: today,
            identity: "壬水 · 紫微天府",
            oneLiner: WidgetDailyCopy.pausedOneLinerZh,
            yiJiHeadline: nil,
            scoreCategories: [],
            isPremium: false,
            publishedAt: "2026-11-30T08:00:00Z",
            isPaused: true,
            isRead: true,
            glanceMode: .identity
        )
        let face = WidgetDailyBridge.resolveFace(payload: paused, glanceMode: .identity)
        XCTAssertEqual(face.kind, .paused)
        XCTAssertNotEqual(face.kind, .identityOnly)
    }

    func testStaleWaitingIgnoresMode() {
        let stale = WidgetDailyPayload(
            calendarDay: "1999-01-01",
            identity: "壬水 · 紫微天府",
            oneLiner: "昨日句子",
            yiJiHeadline: nil,
            scoreCategories: [],
            isPremium: false,
            publishedAt: "1999-01-01T08:00:00Z",
            glanceMode: .readPrefer
        )
        let face = WidgetDailyBridge.resolveFace(payload: stale, glanceMode: .readPrefer)
        XCTAssertEqual(face.kind, .waiting)
        XCTAssertFalse(face.oneLiner.contains("昨日"))
    }

    // MARK: - Deep link + publisher

    func testDeepLinkUnchangedByMode() {
        let day = "2026-11-30"
        let url = WidgetDeepLink.dailyURL(calendarDay: day)
        XCTAssertEqual(WidgetDeepLink.calendarDay(from: url), day)
        XCTAssertTrue(WidgetDeepLink.isWidgetSource(url))
    }

    func testSetGlanceModeStampsPayloadAndReloads() {
        WidgetGlanceModeSettings.save(.todayLine, defaults: defaults)
        let today = WidgetDailyStore.calendarDay(for: .now)
        let seed = WidgetDailyPayload(
            calendarDay: today,
            identity: "壬水 · 紫微天府",
            oneLiner: "今天先安頓自己。",
            yiJiHeadline: nil,
            scoreCategories: [],
            isPremium: false,
            publishedAt: "2026-11-30T08:00:00Z",
            glanceMode: .todayLine
        )
        _ = store.save(seed)

        let applied = WidgetDailyPublisher.setGlanceMode(
            .identity,
            store: store,
            defaults: defaults,
            trackAnalytics: false
        )
        XCTAssertEqual(applied, .identity)
        XCTAssertEqual(WidgetGlanceModeSettings.load(defaults: defaults), .identity)
        XCTAssertEqual(store.load()?.glanceMode, .identity)
    }

    // MARK: - Ethics / no paywall chrome

    func testNoPaywallOrStreakOnModeSurfaces() {
        for mode in WidgetGlanceMode.allCases {
            XCTAssertFalse(mode.labelZh.contains("升級"))
            XCTAssertFalse(mode.labelEn.lowercased().contains("premium"))
            XCTAssertFalse(mode.detailZh.contains("streak"))
            XCTAssertFalse(mode.detailZh.contains("大凶"))
        }
        XCTAssertEqual(WidgetDailyBridge.glanceModeSetEvent, "widget_glance_mode_set")
        XCTAssertEqual(WidgetDailyBridge.faceRenderedEvent, "widget_face_rendered")
    }

    func testProfileWiresGlancePicker() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // NorthStarTests
            .deletingLastPathComponent() // ios
            .appendingPathComponent("NorthStar/Views/ProfileView.swift")
        let source = try String(contentsOf: root, encoding: .utf8)
        XCTAssertTrue(source.contains("widgetGlanceMode"))
        XCTAssertTrue(source.contains("WidgetDailyPublisher.setGlanceMode"))
        XCTAssertTrue(source.contains("小工具"))
        XCTAssertFalse(source.contains("SoftPaywall"))
        // Picker lives outside 訂閱 section — no paywall in front of basic glance.
        let widgetIdx = try XCTUnwrap(source.range(of: "小工具")?.lowerBound)
        let subscribeIdx = try XCTUnwrap(source.range(of: "section(\"訂閱\")")?.lowerBound)
        XCTAssertLessThan(widgetIdx, subscribeIdx)
    }
}
