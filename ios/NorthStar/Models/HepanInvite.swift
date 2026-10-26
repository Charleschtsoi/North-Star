import Foundation

/// Consent-first 合盤 invite copy + helpers (NS-90).
///
/// Empty-state CTA and share payloads never embed birth date/time/place/chart JSON.
enum HepanInviteCopy {
    /// Primary empty-state CTA (繁中).
    static let emptyCTATitleZh = "邀請好友合盤"
    /// Short agency supporting line — not ranking / fear teaser.
    static let emptyCTABodyZh = "對方接受後，才會一起看合盤節奏。邀請連結不含你的出生資料。"
    static let emptyCTABodyEn = "They accept first — then we look at how you move together. The invite never carries your birth data."
    /// Quiet pending / expired copy — no guilt nudge.
    static let pendingOutgoingZh = "邀請待對方確認"
    static let expiredQuietZh = "邀請已過期，可重新發送。"
    static let resendZh = "重新發送邀請"
    static let shareSheetHintZh = "分享邀請連結或 QR — 不含命盤資料"
    static let revokeZh = "解除合盤"
    static let revokeConfirmZh = "解除後雙方都看不到彼此的合盤資料。"
    /// Contacts sync is opt-in and never auto-sends.
    static let contactsOptInZh = "同步通訊錄（選用）"
    static let contactsNeverAutoZh = "即使開啟同步，也不會自動寄送邀請。"

    /// Fragments banned from empty / invite surfaces (ranking / fear).
    static let bannedFragments: [String] = [
        "不合盤",
        "大凶",
        "錯過緣分",
        "排名",
        "靈魂伴侶命定",
        "不適合往來",
        "你落後了",
    ]

    static func containsBannedFragment(_ text: String) -> Bool {
        bannedFragments.contains { text.contains($0) }
    }
}

/// Opaque invite deep-link helpers (NS-90).
enum HepanInviteLink {
    static let prefix = "northstar://hepan/invite/"
    static let ttlDays = 7

    /// Keys that must never appear in a share / QR payload.
    static let birthPayloadBanlist: [String] = [
        "birth_date", "birth_time", "birth_place",
        "birthDate", "birthTime", "birthPlace",
        "lat", "lng", "latitude", "longitude",
        "chart_json", "chartJson",
        "day_master", "dayMaster",
        "pillars", "stems", "branches",
    ]

    static func isInviteDeepLink(_ raw: String) -> Bool {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix(prefix)
    }

    static func token(from raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix(prefix) {
            return String(trimmed.dropFirst(prefix.count))
        }
        return trimmed
    }

    /// True when a payload string looks free of birth/chart fields.
    static func payloadContainsNoBirthData(_ payload: String) -> Bool {
        let lower = payload.lowercased()
        for banned in birthPayloadBanlist {
            if lower.contains(banned.lowercased()) { return false }
        }
        // Raw ISO dates / time patterns are also forbidden in invite links.
        if payload.contains("chart_json") || payload.contains("\"pillars\"") {
            return false
        }
        return isInviteDeepLink(payload) || !payload.contains("birth")
    }
}

/// Local contacts-sync preference (NS-90) — opt-in; never auto-send.
struct HepanContactsSyncPreference: Equatable, Sendable {
    var optIn: Bool
    /// Always false — product rule, not a user toggle.
    let autoSendInvites: Bool

    static let `default` = HepanContactsSyncPreference(optIn: false, autoSendInvites: false)

    init(optIn: Bool, autoSendInvites: Bool = false) {
        self.optIn = optIn
        // Hard force: contacts sync never auto-sends invites.
        self.autoSendInvites = false
    }
}
