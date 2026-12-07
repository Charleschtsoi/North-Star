import Foundation

/// Invitee 「收到合盤邀請」 calm land → personal wow → informed accept (NS-132).
///
/// Deep link / QR opens a dedicated flow: show inviter + 友情 intent, ensure the
/// invitee has a chart identity (日主·命宮), explain summary-scope accept
/// (NS-119), then call the NS-90 consent path. No mid-flow Contacts /
/// Notification permission and no paywall on the free first friendship.
enum HepanInviteeLand {
    /// Flow steps inside the invitee land cover.
    enum Step: String, Equatable, Sendable, CaseIterable {
        /// Calm land — inviter display name + relationship intent.
        case land
        /// No chart yet — minimal birth / NS-122 draft resume.
        case birthNeeded
        /// Personal identity wow (日主·命宮).
        case wow
        /// 「接受後會怎樣」 + Accept / Not now.
        case informedAccept
    }

    /// Default relationship intent language (never soulmate-fate).
    static let defaultIntent: HepanRelationshipLens = .friendship

    /// Analytics event names (mirrored on `AnalyticsEvent`).
    enum AnalyticsName {
        static let landOpen = "hepan_invitee_land_open"
        static let wowShown = "hepan_invitee_wow_shown"
        static let accept = "hepan_invitee_accept"
        static let deferEvent = "hepan_invitee_defer"
    }

    /// UserDefaults prefix — `inviteeLandSeen` per opaque token.
    static let seenKeyPrefix = "northstar.hepanInviteeLand.seen."

    /// Fragments banned from invitee land / wow / accept copy.
    static let bannedFragments: [String] = [
        "soulmate",
        "靈魂伴侶",
        "命定",
        "命運已定",
        "不合盤",
        "大凶",
        "錯過緣分",
        "趕緊",
        "他們在等",
        "friends are waiting",
        "expire in",
        "一小時後失效",
        "必須接受",
        "通訊錄",
        "Contacts",
        "開啟通知",
        "升級",
        "訂閱",
        "Premium",
        "付費",
        "paywall",
    ]

    // MARK: - Soft copy

    enum SoftCopy {
        static let landTitleZh = "收到合盤邀請"
        static let landTitleEn = "合盤 invite"
        static let landBodyZh = "對方想和你一起看相處節奏——先確認你的雙盤身份，再決定要不要接受。"
        static let landBodyEn = "They’d like to look at how you move together — confirm your dual identity first, then choose."
        static let inviterFallbackZh = "一位北辰朋友"
        static let inviterFallbackEn = "A 北辰 friend"
        static let intentLineZh = "關係方向：友情（可之後再調整）"
        static let intentLineEn = "Lens: friendship (you can change later)"
        static let continueZh = "繼續"
        static let continueEn = "Continue"

        static let birthTitleZh = "先排自己的盤"
        static let birthTitleEn = "Set up your chart first"
        static let birthBodyZh = "接受合盤前，需要你的日主·命宮身份。我們只問出生資料，不會打開通訊錄或通知權限。"
        static let birthBodyEn = "You’ll need a 日主·命宮 identity before accepting. Birth details only — no Contacts or notification prompts."
        static let birthCaptureZh = "填寫出生資料"
        static let birthCaptureEn = "Enter birth details"
        static let draftResumeZh = "接著排盤"
        static let draftResumeEn = "Continue setup"

        static let wowEyebrowZh = "你的雙盤身份"
        static let wowEyebrowEn = "Your dual identity"
        static let wowConfirmZh = "這是你——確認後再看接受會怎樣。"
        static let wowConfirmEn = "This is you — next, see what accept means."

        static let afterTitleZh = "接受後會怎樣"
        static let afterTitleEn = "What accept unlocks"
        static let afterSummaryZh = "解鎖雙盤合盤摘要：相處節奏、宜忌提示與今日相處。"
        static let afterSummaryEn = "Unlocks the dual 合盤 summary — shared rhythm, tips, and today’s glance."
        static let afterFullZh = "完整命盤互看，之後需雙方再同意（可隨時改回摘要）。"
        static let afterFullEn = "Full natal peek needs a later mutual opt-in (you can return to summary anytime)."
        static let afterRevokeZh = "任何一方都可以解除合盤，不會刪除你自己的命盤。"
        static let afterRevokeEn = "Either of you can revoke 合盤 — your own chart stays."
        static let acceptZh = "接受合盤"
        static let acceptEn = "Accept"
        static let deferZh = "先不要"
        static let deferEn = "Not now"
        static let closeZh = "關閉"
        static let closeEn = "Close"
        static let freeNoteZh = "免費版的第一位好友合盤不需升級。"
        static let freeNoteEn = "Your first free friendship needs no upgrade."
    }

    // MARK: - Persistence

    static func seenKey(for token: String) -> String {
        seenKeyPrefix + token
    }

    static func hasSeenLand(token: String, defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: seenKey(for: token))
    }

    static func markLandSeen(token: String, defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: seenKey(for: token))
    }

    // MARK: - Flow

    /// Resolve the first step when the cover opens.
    ///
    /// Reopening a seen invite with a chart skips rebirth and lands on
    /// 「接受後會怎樣」; without a chart we resume birth / draft.
    static func initialStep(
        hasChart: Bool,
        landSeen: Bool
    ) -> Step {
        if !hasChart {
            return landSeen ? .birthNeeded : .land
        }
        if landSeen {
            return .informedAccept
        }
        return .land
    }

    /// Advance after the calm land screen.
    static func stepAfterLand(hasChart: Bool) -> Step {
        hasChart ? .wow : .birthNeeded
    }

    /// Advance after birth capture / draft resume yields an identity.
    static func stepAfterBirthReady() -> Step { .wow }

    /// Advance after identity wow confirm.
    static func stepAfterWow() -> Step { .informedAccept }

    /// Whether Accept may fire (NS-90) — requires chart identity on device.
    static func canAccept(hasChart: Bool) -> Bool { hasChart }

    /// Free first-friendship accept must never present a paywall gate.
    static func allowsPaywallOnAccept(isFreeFirstFriendship: Bool) -> Bool {
        !isFreeFirstFriendship
    }

    /// Mid-flow OS permission prompts are forbidden (Contacts / Notification).
    static let forbiddenPermissionPrompts: [String] = [
        "CNContactStore",
        "requestAccess",
        "requestAuthorization",
        "UNUserNotificationCenter",
    ]

    // MARK: - Copy helpers

    static func inviterLabel(
        displayName: String?,
        username: String?,
        language: AppPreferencesStore.Language
    ) -> String {
        let trimmedName = displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmedName.isEmpty { return trimmedName }
        let trimmedUser = username?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmedUser.isEmpty { return trimmedUser }
        return language == .en ? SoftCopy.inviterFallbackEn : SoftCopy.inviterFallbackZh
    }

    static func intentLine(language: AppPreferencesStore.Language) -> String {
        language == .en ? SoftCopy.intentLineEn : SoftCopy.intentLineZh
    }

    static func containsBannedFragment(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedFragments.contains { fragment in
            lower.contains(fragment.lowercased())
        }
    }

    /// All primary soft-copy strings for ban-list / smoke checks.
    static var allSoftCopyStrings: [String] {
        [
            SoftCopy.landTitleZh, SoftCopy.landBodyZh,
            SoftCopy.intentLineZh, SoftCopy.birthBodyZh,
            SoftCopy.wowConfirmZh, SoftCopy.afterTitleZh,
            SoftCopy.afterSummaryZh, SoftCopy.afterFullZh,
            SoftCopy.afterRevokeZh, SoftCopy.acceptZh,
            SoftCopy.deferZh, SoftCopy.freeNoteZh,
            SoftCopy.landTitleEn, SoftCopy.landBodyEn,
            SoftCopy.intentLineEn, SoftCopy.birthBodyEn,
            SoftCopy.wowConfirmEn, SoftCopy.afterTitleEn,
            SoftCopy.afterSummaryEn, SoftCopy.afterFullEn,
            SoftCopy.afterRevokeEn, SoftCopy.acceptEn,
            SoftCopy.deferEn, SoftCopy.freeNoteEn,
        ]
    }
}
