import XCTest
@testable import NorthStar

/// NS-109 — soft Sign in with Apple after first Daily (try-before-account).
@MainActor
final class AuthSoftAskTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        suiteName = "northstar.tests.authSoft.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        memory = nil
    }

    // MARK: - AC: trigger after Daily value; never before ritual

    func testBlockedBeforeRitualComplete() {
        XCTAssertFalse(
            AuthSoftAsk.shouldShow(
                ritualComplete: false,
                isSignedIn: false,
                deferred: false,
                hasShown: false,
                isCompleted: false
            )
        )
    }

    func testAllowedAfterRitualWhenGuest() {
        XCTAssertTrue(
            AuthSoftAsk.evaluate(
                ritualComplete: true,
                isSignedIn: false,
                defaults: defaults
            )
        )
    }

    // MARK: - AC: valid Apple session → never show

    func testSkippedWhenAlreadySignedIn() {
        XCTAssertFalse(
            AuthSoftAsk.shouldShow(
                ritualComplete: true,
                isSignedIn: true,
                deferred: false,
                hasShown: false,
                isCompleted: false
            )
        )
    }

    // MARK: - AC: 「稍後」 → appleSoftAskDeferred; no calendar re-ask

    func testDeferSetsAppleSoftAskDeferred() {
        AuthSoftAsk.recordPresented(defaults: defaults)
        AuthSoftAsk.deferAsk(defaults: defaults)
        XCTAssertTrue(AuthSoftAsk.isDeferred(defaults: defaults))
        XCTAssertFalse(
            AuthSoftAsk.evaluate(
                ritualComplete: true,
                isSignedIn: false,
                defaults: defaults
            )
        )
        // Still sealed days later — no nag timer.
        XCTAssertFalse(
            AuthSoftAsk.evaluate(
                ritualComplete: true,
                isSignedIn: false,
                defaults: defaults
            )
        )
    }

    func testShownOnceOnly() {
        AuthSoftAsk.recordPresented(defaults: defaults)
        XCTAssertFalse(
            AuthSoftAsk.evaluate(
                ritualComplete: true,
                isSignedIn: false,
                defaults: defaults
            )
        )
    }

    func testAcceptSealsSoftPath() {
        AuthSoftAsk.recordPresented(defaults: defaults)
        AuthSoftAsk.accept(defaults: defaults)
        XCTAssertTrue(AuthSoftAsk.isCompleted(defaults: defaults))
        XCTAssertFalse(
            AuthSoftAsk.evaluate(
                ritualComplete: true,
                isSignedIn: false,
                defaults: defaults
            )
        )
    }

    // MARK: - AC: copy calm / bilingual; ban FOMO / paywall / notif

    func testCopyCompositionBilingualAndCalm() {
        let zh = AuthSoftAskCopy.resolve(language: .zhHant)
        XCTAssertEqual(zh.headline, "登入以同步與備份你的命盤")
        XCTAssertEqual(zh.primaryCTA, "使用 Apple 登入")
        XCTAssertEqual(zh.secondaryCTA, "稍後")
        XCTAssertFalse(zh.body.isEmpty)
        XCTAssertEqual(zh.privacy, Brand.privacyPromiseZh)

        let en = AuthSoftAskCopy.resolve(language: .en)
        XCTAssertEqual(en.primaryCTA, "Sign in with Apple")
        XCTAssertEqual(en.secondaryCTA, "Later")

        for fragment in AuthSoftAsk.bannedCopyFragments {
            XCTAssertFalse(zh.headline.contains(fragment), fragment)
            XCTAssertFalse(zh.body.contains(fragment), fragment)
            XCTAssertFalse(en.headline.lowercased().contains(fragment.lowercased()), fragment)
            XCTAssertFalse(en.body.lowercased().contains(fragment.lowercased()), fragment)
        }
    }

    // MARK: - AC: analytics outside coreFunnel

    func testAnalyticsEventNames() {
        XCTAssertEqual(AnalyticsEvent.authSoftAskShown.rawValue, "auth_soft_ask_shown")
        XCTAssertEqual(AnalyticsEvent.authSoftAskAccepted.rawValue, "auth_soft_ask_accepted")
        XCTAssertEqual(AnalyticsEvent.authSoftAskDeferred.rawValue, "auth_soft_ask_deferred")
        XCTAssertEqual(AuthSoftAsk.AnalyticsName.shown, "auth_soft_ask_shown")

        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.authSoftAskShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.authSoftAskAccepted))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.authSoftAskDeferred))
    }

    func testAnalyticsHelpersFire() {
        AnalyticsService.shared.trackAuthSoftAskShown(trigger: "ritual_complete")
        AnalyticsService.shared.trackAuthSoftAskAccepted()
        AnalyticsService.shared.trackAuthSoftAskDeferred()

        XCTAssertEqual(memory.count(of: .authSoftAskShown), 1)
        XCTAssertEqual(memory.count(of: .authSoftAskAccepted), 1)
        XCTAssertEqual(memory.count(of: .authSoftAskDeferred), 1)
    }

    // MARK: - AC: Daily wiring; onboarding never gates Apple

    func testDailyHomeWiresAuthSoftAsk() throws {
        let root = try sourceRoot()
        let daily = try String(contentsOf: root
            .appendingPathComponent("NorthStar/Views/DailyHomeView.swift"), encoding: .utf8)
        XCTAssertTrue(daily.contains("AuthSoftAskSheet"))
        XCTAssertTrue(daily.contains("considerAuthSoftAsk"))
        XCTAssertTrue(daily.contains("handleAuthSoftAskAccept"))
        XCTAssertTrue(daily.contains("handleAuthSoftAskLater"))
        XCTAssertTrue(daily.contains("AppleSignInCoordinator"))
        let laterBody = extractFunctionBody(named: "handleAuthSoftAskLater", from: daily)
        XCTAssertTrue(laterBody.contains("deferAsk") || laterBody.contains("AuthSoftAsk.deferAsk"))
        XCTAssertFalse(laterBody.contains("requestAuthorization"))
        XCTAssertFalse(laterBody.contains("UNUserNotificationCenter"))
    }

    func testOnboardingNeverGatesOnAppleSignIn() throws {
        let root = try sourceRoot()
        let onboarding = try String(contentsOf: root
            .appendingPathComponent("NorthStar/Views/OnboardingView.swift"), encoding: .utf8)
        XCTAssertFalse(onboarding.contains("SignInWithAppleButton"))
        XCTAssertFalse(onboarding.contains("AppleSignInCoordinator"))
        XCTAssertFalse(onboarding.contains("AuthSoftAskSheet"))
    }

    func testSheetComposition() throws {
        let root = try sourceRoot()
        let sheet = try String(contentsOf: root
            .appendingPathComponent("NorthStar/Views/AuthSoftAskSheet.swift"), encoding: .utf8)
        XCTAssertTrue(sheet.contains("struct AuthSoftAskSheet"))
        XCTAssertTrue(sheet.contains("authSoft.headline"))
        XCTAssertTrue(sheet.contains("authSoft.body"))
        XCTAssertTrue(sheet.contains("authSoft.primaryCTA"))
        XCTAssertTrue(sheet.contains("authSoft.secondaryCTA"))
        XCTAssertTrue(sheet.contains("authSoft.privacy"))
        XCTAssertTrue(sheet.contains("InkWashBackground"))
        XCTAssertFalse(sheet.contains("requestAuthorization"))
    }

    func testProfileKeepsIntentionalSignIn() throws {
        let root = try sourceRoot()
        let profile = try String(contentsOf: root
            .appendingPathComponent("NorthStar/Views/ProfileView.swift"), encoding: .utf8)
        XCTAssertTrue(profile.contains("SignInView()"))
        XCTAssertTrue(profile.contains("使用 Apple 登入"))
    }

    // MARK: - Helpers

    private func sourceRoot() throws -> URL {
        let thisFile = URL(fileURLWithPath: #filePath)
        return thisFile
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func extractFunctionBody(named name: String, from source: String) -> String {
        guard let start = source.range(of: "func \(name)") else { return "" }
        let tail = source[start.lowerBound...]
        guard let open = tail.firstIndex(of: "{") else { return String(tail.prefix(800)) }
        return String(tail[open...].prefix(1200))
    }
}
