import XCTest
@testable import NorthStar

/// NS-118 — 合盤 「今日相處」 day-bound mutual glance (finite social ritual).
@MainActor
final class HepanTodayGlanceTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
        defaults = UserDefaults(suiteName: "hepan.today.tests.\(UUID().uuidString)")!
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
        if let suite = defaults?.dictionaryRepresentation().keys {
            for key in suite {
                defaults.removeObject(forKey: key)
            }
        }
        defaults = nil
    }

    private func sampleCompare(
        bazi: Int = 72,
        ziwei: Int = 58
    ) -> CompatibilityCompareDTO {
        CompatibilityCompareDTO(
            overallScore: (bazi + ziwei) / 2,
            baziScore: bazi,
            ziweiScore: ziwei,
            category: "友情",
            categoryScore: (bazi + ziwei) / 2,
            categories: ["愛情": 70, "友情": 71, "事業夥伴": 69],
            categoryLabels: ["愛情", "友情", "事業夥伴"],
            summaryZh: "八字 \(bazi) · 紫微 \(ziwei)"
        )
    }

    private func sampleFriend(
        id: String,
        username: String,
        canCompare: Bool = true
    ) -> FriendListItemDTO {
        let perms = ChartSharePermissionsDTO(
            shareSummary: true,
            shareBazi: true,
            shareZiwei: true
        )
        return FriendListItemDTO(
            userId: id,
            username: username,
            displayName: nil,
            status: "accepted",
            method: "username",
            myPermissions: perms,
            theirPermissions: perms,
            canCompare: canCompare
        )
    }

    // MARK: - AC: day-bound lead + tip under lens

    func testResolveDayBoundLeadAndTipUnderLens() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = cal.date(from: DateComponents(year: 2026, month: 11, day: 23))!
        let content = HepanTodayGlance.resolve(
            compare: sampleCompare(),
            friendId: "u1",
            friendUsername: "alice",
            lens: .friendship,
            now: day,
            calendar: cal
        )
        XCTAssertEqual(content.dayKey, "2026-11-23")
        XCTAssertFalse(content.leadZh.isEmpty)
        XCTAssertLessThanOrEqual(content.leadZh.count, HepanTodayGlance.maxCharsLead)
        XCTAssertNotNil(content.tipZh)
        XCTAssertLessThanOrEqual((content.tipZh ?? "").count, HepanTodayGlance.maxCharsTip)
        XCTAssertTrue(content.showsFull)
        XCTAssertTrue(content.id.contains("2026-11-23"))
        XCTAssertEqual(content.lens, .friendship)
        // Soft dual grounding language — not a static natal dump title.
        XCTAssertEqual(HepanTodayGlance.SoftCopy.titleZh, "今日相處")
        XCTAssertTrue(HepanTodayGlance.SoftCopy.dualGroundingZh.contains("八字流日"))
        XCTAssertTrue(HepanTodayGlance.SoftCopy.dualGroundingZh.contains("紫微流日"))
    }

    func testLensRetargetsWithoutRanking() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = cal.date(from: DateComponents(year: 2026, month: 11, day: 23))!
        let love = HepanTodayGlance.resolve(
            compare: sampleCompare(bazi: 80, ziwei: 40),
            friendId: "u1",
            friendUsername: "bob",
            lens: .love,
            now: day,
            calendar: cal
        )
        let career = HepanTodayGlance.resolve(
            compare: sampleCompare(bazi: 80, ziwei: 40),
            friendId: "u1",
            friendUsername: "bob",
            lens: .career,
            now: day,
            calendar: cal
        )
        XCTAssertNotEqual(love.leadZh, career.leadZh)
        XCTAssertFalse(love.leadZh.contains("大凶"))
        XCTAssertFalse(career.leadZh.contains("不宜往來"))
    }

    // MARK: - AC: finite 「今日已收」; same-day reopen calm

    func testFiniteCompleteAndSameDayReopen() {
        let dayKey = "2026-11-23"
        XCTAssertFalse(HepanTodayGlance.isRead(friendId: "u1", dayKey: dayKey, defaults: defaults))
        HepanTodayGlance.markRead(friendId: "u1", dayKey: dayKey, defaults: defaults)
        XCTAssertTrue(HepanTodayGlance.isRead(friendId: "u1", dayKey: dayKey, defaults: defaults))
        // Idempotent.
        HepanTodayGlance.markRead(friendId: "u1", dayKey: dayKey, defaults: defaults)
        XCTAssertTrue(
            HepanTodayGlance.shouldPresentComplete(isRead: true, userExpanded: false)
        )
        XCTAssertFalse(
            HepanTodayGlance.shouldPresentComplete(isRead: true, userExpanded: true)
        )
        XCTAssertEqual(HepanTodayGlance.SoftCopy.completeZh, "今日已收")
    }

    // MARK: - AC: ≤1 list highlight; dismissible; no FOMO

    func testListHighlightAtMostOneAndDismissible() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = cal.date(from: DateComponents(year: 2026, month: 11, day: 23))!
        let friends = [
            sampleFriend(id: "a", username: "alice"),
            sampleFriend(id: "b", username: "bob"),
            sampleFriend(id: "c", username: "cara", canCompare: false),
        ]
        let highlight = HepanTodayGlance.listHighlight(
            friends: friends,
            compareProvider: { _ in nil },
            now: day,
            calendar: cal,
            defaults: defaults
        )
        XCTAssertNotNil(highlight)
        XCTAssertEqual(highlight?.dayKey, "2026-11-23")
        // Only accepted canCompare friends rotate — never FOMO “3 friends have bad days”.
        XCTAssertNotEqual(highlight?.friendId, "c")
        XCTAssertFalse((highlight?.leadZh ?? "").contains("3 friends"))
        XCTAssertFalse((highlight?.leadZh ?? "").contains("壞運"))

        HepanTodayGlance.dismissListHighlight(dayKey: "2026-11-23", defaults: defaults)
        let after = HepanTodayGlance.listHighlight(
            friends: friends,
            compareProvider: { _ in nil },
            now: day,
            calendar: cal,
            defaults: defaults
        )
        XCTAssertNil(after)
    }

    func testListHighlightDeterministicPerDay() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = cal.date(from: DateComponents(year: 2026, month: 11, day: 23))!
        let friends = [
            sampleFriend(id: "a", username: "alice"),
            sampleFriend(id: "b", username: "bob"),
        ]
        let first = HepanTodayGlance.listHighlight(
            friends: friends,
            compareProvider: { _ in nil },
            now: day,
            calendar: cal,
            defaults: defaults
        )
        let second = HepanTodayGlance.listHighlight(
            friends: friends,
            compareProvider: { _ in nil },
            now: day,
            calendar: cal,
            defaults: defaults
        )
        XCTAssertEqual(first?.friendId, second?.friendId)
    }

    // MARK: - AC: ban list + free full glance

    func testBanListAndFreeFull() {
        for fragment in ["大凶", "不宜往來", "streak", "對方已看"] {
            XCTAssertTrue(HepanTodayGlance.bannedFragments.contains(fragment))
        }
        let content = HepanTodayGlance.resolve(
            compare: sampleCompare(),
            friendId: "u1",
            friendUsername: "alice",
            lens: .friendship
        )
        XCTAssertTrue(content.showsFull)
        XCTAssertFalse(HepanTodayGlance.containsBannedFragment(content.leadZh))
        if let tip = content.tipZh {
            XCTAssertFalse(HepanTodayGlance.containsBannedFragment(tip))
        }
        XCTAssertTrue(
            HepanTodayGlance.SoftCopy.freeFullNoteZh.contains("免費")
        )
    }

    // MARK: - AC: analytics helpers

    func testAnalyticsHelpersOutsideCoreFunnel() {
        AnalyticsService.shared.trackHepanTodayView(
            friendId: "u1",
            dayKey: "2026-11-23",
            lens: "友情"
        )
        AnalyticsService.shared.trackHepanTodayComplete(
            friendId: "u1",
            dayKey: "2026-11-23"
        )
        AnalyticsService.shared.trackHepanTodayListHighlightDismiss(dayKey: "2026-11-23")
        XCTAssertEqual(memory.count(of: .hepanTodayView), 1)
        XCTAssertEqual(memory.count(of: .hepanTodayComplete), 1)
        XCTAssertEqual(memory.count(of: .hepanTodayListHighlightDismiss), 1)
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanTodayView))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanTodayComplete))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanTodayListHighlightDismiss))
        XCTAssertEqual(AnalyticsEvent.hepanTodayView.rawValue, "hepan_today_view")
        XCTAssertEqual(AnalyticsEvent.hepanTodayComplete.rawValue, "hepan_today_complete")
        XCTAssertEqual(
            AnalyticsEvent.hepanTodayListHighlightDismiss.rawValue,
            "hepan_today_list_highlight_dismiss"
        )
    }

    func testDayKeyAlignedWithLocalCalendar() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = cal.date(from: DateComponents(year: 2026, month: 3, day: 5, hour: 23))!
        XCTAssertEqual(
            HepanTodayGlance.dayKey(for: day, calendar: cal),
            LocalCalendarDayStore.dayKey(for: day, calendar: cal)
        )
    }
}
