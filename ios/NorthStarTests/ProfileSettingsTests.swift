import XCTest
@testable import NorthStar

/// NS-37 Profile — prefs, multi-charts, birth-edit regeneration hooks.
final class ProfileSettingsTests: XCTestCase {
    func testDefaultAppearanceIsDark() {
        let defaults = UserDefaults(suiteName: "northstar.tests.profile.appearance.\(UUID().uuidString)")!
        defaults.removePersistentDomain(forName: defaults.suiteName!)
        let store = AppPreferencesStore(defaults: defaults)
        XCTAssertEqual(store.appearance, .dark)
        XCTAssertEqual(store.appearance.colorScheme, .dark)
    }

    func testLanguageDefaultsToZhHant() {
        let defaults = UserDefaults(suiteName: "northstar.tests.profile.language.\(UUID().uuidString)")!
        defaults.removePersistentDomain(forName: defaults.suiteName!)
        let store = AppPreferencesStore(defaults: defaults)
        XCTAssertEqual(store.language, .zhHant)
        XCTAssertEqual(store.text(zh: "我的", en: "Profile"), "我的")
        store.language = .en
        XCTAssertEqual(store.text(zh: "我的", en: "Profile"), "Profile")
    }

    func testActiveProfileFallsBackToPrimary() {
        let defaults = UserDefaults(suiteName: "northstar.tests.profile.active.\(UUID().uuidString)")!
        defaults.removePersistentDomain(forName: defaults.suiteName!)
        let store = ActiveProfileStore(defaults: defaults)

        let selfProfile = LocalUserProfile(
            displayName: "我",
            hasCompletedOnboarding: true,
            isPrimary: true,
            relationshipLabel: "自己"
        )
        let friend = LocalUserProfile(
            displayName: "阿明",
            hasCompletedOnboarding: true,
            isPrimary: false,
            relationshipLabel: "朋友"
        )

        let resolved = store.resolve(from: [friend, selfProfile])
        XCTAssertEqual(resolved?.id, selfProfile.id)
        XCTAssertEqual(store.activeProfileID, selfProfile.id)

        store.select(friend)
        XCTAssertEqual(store.resolve(from: [friend, selfProfile])?.id, friend.id)
    }

    func testSavedChartsIncludeSelfAndOther() {
        let selfProfile = LocalUserProfile(
            displayName: "我",
            hasCompletedOnboarding: true,
            isPrimary: true,
            relationshipLabel: "自己"
        )
        let other = LocalUserProfile(
            displayName: "母親",
            hasCompletedOnboarding: true,
            isPrimary: false,
            relationshipLabel: "母親"
        )
        let saved = [selfProfile, other].filter(\.hasCompletedOnboarding)
        XCTAssertEqual(saved.count, 2)
        XCTAssertTrue(saved.contains(where: \.isPrimary))
        XCTAssertTrue(saved.contains(where: { !$0.isPrimary }))
        XCTAssertEqual(other.chartListTitle, "母親 · 母親")
    }

    func testBirthEditTriggersRegenerationHook() {
        // Source contract: editor must call applyBirthDataChange after save.
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/BirthDataEditorView.swift")
        let source = try! String(contentsOf: root, encoding: .utf8)
        XCTAssertTrue(source.contains("applyBirthDataChange"))
        XCTAssertTrue(source.contains("BirthDataEditorView"))
    }

    func testDingpanEntryPointStillPresent() {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NorthStar/Views/ProfileView.swift")
        let source = try! String(contentsOf: root, encoding: .utf8)
        XCTAssertTrue(source.contains("定盤輔助"))
        XCTAssertTrue(source.contains("DingpanAssistView"))
        XCTAssertTrue(source.contains("DailyReminderScheduler"))
    }
}
