import XCTest
@testable import NorthStar

/// NS-93 — Defer friends & strip mid-flow OS notification permission from onboarding.
@MainActor
final class OnboardingFriendsDeferTests: XCTestCase {

    func testFriendsTeaserCopyIsInvitational() {
        let content = OnboardingFriendsTeaserBuilder.make()
        XCTAssertEqual(content.skipCTAZh, "有空再邀請")
        XCTAssertEqual(content.skipCTAEn, "Invite later")
        XCTAssertTrue(content.bodyZh.contains("有空再邀請") || content.skipCTAZh == "有空再邀請")
        XCTAssertTrue(OnboardingFriendsTeaserBuilder.isCopySafe(content))
        for fragment in OnboardingFriendsTeaserBuilder.bannedFragments {
            XCTAssertFalse(
                OnboardingFriendsTeaserBuilder.isCopySafe("請注意\(fragment)"),
                "Banned fragment should fail safety: \(fragment)"
            )
        }
        XCTAssertTrue(
            OnboardingFriendsTeaserBuilder.bannedFragments.contains("朋友都在等你")
        )
    }

    func testOnboardingNeverCallsRequestAuthorization() throws {
        let onboarding = try readSource("NorthStar/Views/OnboardingView.swift")
        let climax = try readSource("NorthStar/Views/OnboardingClimaxView.swift")
        let teaser = try readSource("NorthStar/Views/OnboardingFriendsTeaserSheet.swift")
        for source in [climax, teaser] {
            XCTAssertFalse(source.contains("requestAuthorization"))
            XCTAssertFalse(source.contains("UNUserNotificationCenter"))
        }
        let finishRange = onboarding.range(of: "func finishOnboarding")!
        let after = onboarding[finishRange.lowerBound...]
        let end = after.range(of: "\n    private func makeDraftProfile")?.lowerBound
            ?? after.endIndex
        let finish = String(after[..<end])
        XCTAssertFalse(finish.contains("requestAuthorization"))
        XCTAssertFalse(finish.contains("UNUserNotificationCenter"))
        XCTAssertFalse(onboarding.contains("DailyReminderScheduler.requestAuthorization"))
        XCTAssertFalse(onboarding.contains(".requestAuthorization("))
        XCTAssertTrue(onboarding.contains("明天提醒我"))
        XCTAssertTrue(onboarding.contains("markInterestedInReminders"))
        XCTAssertTrue(onboarding.contains("trackOnboardingOsPermissionBlocked"))
        XCTAssertFalse(onboarding.contains("CNContactStore"))
        XCTAssertFalse(onboarding.contains("import Contacts"))
    }

    func testPrimaryPathSkipsFriendsWithoutMandatoryStep() throws {
        let onboarding = try readSource("NorthStar/Views/OnboardingView.swift")
        XCTAssertTrue(onboarding.contains("OnboardingFriendsTeaserSheet"))
        XCTAssertTrue(onboarding.contains("showFriendsTeaser"))
        // Primary climax → finish with skipped outcome (no forced Add Friends).
        XCTAssertTrue(onboarding.contains("friendsOutcome: .skipped"))
        XCTAssertTrue(onboarding.contains("friendsSource: \"climax_primary\""))
        // Secondary opens optional teaser.
        XCTAssertTrue(onboarding.contains("showFriendsTeaser = true"))
        XCTAssertTrue(onboarding.contains("friendsSource: \"friends_teaser_skip\""))
        XCTAssertTrue(onboarding.contains("friendsSource: \"friends_teaser_start\""))
    }

    func testAnalyticsOutsideCoreFunnel() {
        XCTAssertEqual(
            AnalyticsEvent.onboardingFriendsSkipped.rawValue,
            "onboarding_friends_skipped"
        )
        XCTAssertEqual(
            AnalyticsEvent.onboardingFriendsStarted.rawValue,
            "onboarding_friends_started"
        )
        XCTAssertEqual(
            AnalyticsEvent.onboardingOsPermissionBlocked.rawValue,
            "onboarding_os_permission_blocked"
        )
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingFriendsSkipped))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingFriendsStarted))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingOsPermissionBlocked))
    }

    func testNs34TimingSupersessionDocExists() throws {
        let url = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("docs/onboarding/ns93-permission-deferral.md")
        let doc = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(doc.contains("NS-86"))
        XCTAssertTrue(doc.contains("notDetermined"))
        XCTAssertTrue(doc.contains("onboarding_os_permission_blocked"))
        XCTAssertTrue(doc.localizedCaseInsensitiveContains("obsolete")
            || doc.localizedCaseInsensitiveContains("superseded"))
    }

    private func readSource(_ relative: String) throws -> String {
        let url = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent(relative)
        return try String(contentsOf: url, encoding: .utf8)
    }
}
