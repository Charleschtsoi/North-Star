import Foundation

/// Optional onboarding friends teaser — invitational, never FOMO (NS-93).
///
/// Spec §3.1 listed Add Friends mid-flow; NS-93 makes it skippable so the
/// critical path stays birth → 定盤 → wow → 今日指引. Contacts stay opt-in (NS-90).
struct OnboardingFriendsTeaserContent: Equatable, Sendable {
    let titleZh: String
    let titleEn: String
    let bodyZh: String
    let bodyEn: String
    /// Primary skip — first-class, not a guilt path.
    let skipCTAZh: String
    let skipCTAEn: String
    /// Quieter invite start — no contacts auto-request.
    let startCTAZh: String
    let startCTAEn: String

    static let titleZhDefault = "合盤可以之後再約"
    static let titleEnDefault = "Invite friends when you're ready"
    static let bodyZhDefault = "有空再邀請好友合盤；今天先安頓好自己的雙盤與今日指引。"
    static let bodyEnDefault = "Invite for 合盤 later when you like — settle into your charts and today's guidance first."
    static let skipCTAZhDefault = "有空再邀請"
    static let skipCTAEnDefault = "Invite later"
    static let startCTAZhDefault = "邀請好友"
    static let startCTAEnDefault = "Invite a friend"
}

/// Builds / validates friends-teaser copy (testable without SwiftUI).
enum OnboardingFriendsTeaserBuilder {
    /// FOMO / pressure fragments banned on the optional friends step (NS-93).
    static let bannedFragments: [String] = [
        "朋友都在等你",
        "錯過好友",
        "大家在等",
        "不邀請就",
        "立刻加好友",
        "通訊錄已就緒",
        "自動同步通訊錄",
    ]

    static func make() -> OnboardingFriendsTeaserContent {
        OnboardingFriendsTeaserContent(
            titleZh: OnboardingFriendsTeaserContent.titleZhDefault,
            titleEn: OnboardingFriendsTeaserContent.titleEnDefault,
            bodyZh: OnboardingFriendsTeaserContent.bodyZhDefault,
            bodyEn: OnboardingFriendsTeaserContent.bodyEnDefault,
            skipCTAZh: OnboardingFriendsTeaserContent.skipCTAZhDefault,
            skipCTAEn: OnboardingFriendsTeaserContent.skipCTAEnDefault,
            startCTAZh: OnboardingFriendsTeaserContent.startCTAZhDefault,
            startCTAEn: OnboardingFriendsTeaserContent.startCTAEnDefault
        )
    }

    static func isCopySafe(_ content: OnboardingFriendsTeaserContent) -> Bool {
        let blob = [
            content.titleZh, content.titleEn,
            content.bodyZh, content.bodyEn,
            content.skipCTAZh, content.skipCTAEn,
            content.startCTAZh, content.startCTAEn,
        ].joined(separator: "\n")
        return isCopySafe(blob)
    }

    static func isCopySafe(_ text: String) -> Bool {
        !bannedFragments.contains { text.contains($0) }
    }
}

/// Outcome of the optional friends teaser (NS-93 analytics).
enum OnboardingFriendsOutcome: String, Sendable {
    /// User never added anyone — primary path or 「有空再邀請」.
    case skipped
    /// User chose 「邀請好友」 (still no contacts auto-request).
    case started
}
