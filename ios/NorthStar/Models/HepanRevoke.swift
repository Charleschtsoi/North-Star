import Foundation

/// Soft revoke / 解除合盤 copy + mute preference (NS-146).
///
/// Exit is as easy as entry (NS-90): calm agency language, plain effect list,
/// no guilt / FOMO / streak-loss theater. Birth details never appear here.
enum HepanRevoke {
    /// Analytics — confirm sheet opened (no PII).
    static let openedEvent = "hepan_revoke_opened"
    /// Analytics — user confirmed revoke (no PII).
    static let confirmedEvent = "hepan_revoke_confirmed"

    /// Primary action label (繁中).
    static let actionZh = "解除合盤"
    static let actionEn = "End 合盤"

    /// Agency lead — never 「失去這段緣分」.
    static let agencyLeadZh = "你可以隨時結束。"
    static let agencyLeadEn = "You can end this anytime."

    /// Plain-language effects that stop after confirm.
    static let effectSummaryZh = "合盤摘要"
    static let effectTodayZh = "今日相處"
    static let effectFullChartZh = "互相可見命盤（若已開啟）"
    static let effectSummaryEn = "合盤 summary"
    static let effectTodayEn = "Today together"
    static let effectFullChartEn = "Mutual full-chart view (if enabled)"

    static let effectsIntroZh = "結束後，雙方都看不到："
    static let effectsIntroEn = "After this, neither of you will see:"

    static let cancelZh = "取消"
    static let cancelEn = "Cancel"
    static let confirmZh = "確認解除"
    static let confirmEn = "Confirm"

    /// Secondary opt-in — OFF by default; never bundled as 「也封鎖」.
    static let muteInvitesZh = "不再接收對方的邀請"
    static let muteInvitesEn = "Don’t receive invites from them"
    static let muteInvitesHintZh = "選用。預設不會封鎖，也不會一併勾選。"
    static let muteInvitesHintEn = "Optional. Off by default — never a bundled block."

    static let toastDoneZh = "已解除"
    static let toastDoneEn = "Ended"

    /// Fragments banned from exit / confirm surfaces.
    static let bannedFragments: [String] = [
        "也封鎖",
        "失去這段緣分",
        "緣盡",
        "合盤天數",
        "連續天數",
        "你落後了",
        "錯過緣分",
        "大凶",
        "不合盤就註定",
        "streak",
        "FOMO",
        "birth_date",
        "birth_time",
        "birth_place",
        "birthDate",
        "birthTime",
        "birthPlace",
    ]

    static func containsBannedFragment(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedFragments.contains { lower.contains($0.lowercased()) }
    }

    static func effectLines(language: AppPreferencesStore.Language) -> [String] {
        if language == .en {
            return [effectSummaryEn, effectTodayEn, effectFullChartEn]
        }
        return [effectSummaryZh, effectTodayZh, effectFullChartZh]
    }

    /// Local mute of invites from a former peer (optional secondary on confirm).
    enum InviteMuteStore {
        private static let key = "northstar.hepanRevoke.mutedInviterIds"

        static func isMuted(friendId: String) -> Bool {
            mutedIds().contains(friendId)
        }

        static func mute(friendId: String) {
            var ids = mutedIds()
            guard !ids.contains(friendId) else { return }
            ids.append(friendId)
            UserDefaults.standard.set(ids, forKey: key)
        }

        static func unmute(friendId: String) {
            let ids = mutedIds().filter { $0 != friendId }
            UserDefaults.standard.set(ids, forKey: key)
        }

        static func mutedIds() -> [String] {
            UserDefaults.standard.stringArray(forKey: key) ?? []
        }

        /// Test / reset helper.
        static func clearAll() {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
