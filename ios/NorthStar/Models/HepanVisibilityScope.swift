import Foundation

/// 合盤 mutual visibility scope (NS-119).
///
/// Default after accept is **摘要** (dual weather / agency / today glance) — not a
/// full interactive 命盤 browse of the other person. Full chart peek requires
/// **mutual** 「互相可見命盤」 opt-in; one-sided intent stays pending.
enum HepanVisibilityScope: String, Equatable, Sendable, CaseIterable {
    /// Default — 合盤摘要 only.
    case summary
    /// One side opted into full 命盤; waiting on the other.
    case pendingFull = "pending_full"
    /// Both opted in — interactive chart peek allowed.
    case mutualFull = "mutual_full"

    /// Analytics — summary detail painted (outside `coreFunnel`).
    static let defaultViewEvent = "hepan_visibility_default_view"
    /// Analytics — one-sided full-chart opt-in pending.
    static let optInPendingEvent = "hepan_visibility_opt_in_pending"
    /// Analytics — mutual full-chart enabled.
    static let mutualEnabledEvent = "hepan_visibility_mutual_enabled"
    /// Analytics — full-chart opt-in revoked (friendship kept).
    static let revokedEvent = "hepan_visibility_revoked"

    /// Forbidden surveillance / fear framing (AC + NS-51).
    static let bannedFragments: [String] = [
        "see what they",
        "hiding",
        "偷看",
        "監視",
        "大凶",
        "命運已定",
        "不准",
        "必須公開",
        "FOMO",
        "錯過就看不到",
    ]

    // MARK: - Soft copy

    enum SoftCopy {
        static let titleZh = "可見範圍"
        static let titleEn = "What they can see"
        static let summaryLabelZh = "合盤摘要"
        static let summaryLabelEn = "Compatibility summary"
        static let summaryExplainZh =
            "對方現在只看得到合盤摘要：雙盤相處節奏、宜忌提示與今日相處——看不到你的完整命盤細節。"
        static let summaryExplainEn =
            "Your friend sees the compatibility summary only — dual rhythm, tips, and today’s glance — not your full natal chart."
        static let fullToggleZh = "互相可見命盤"
        static let fullToggleEn = "Share full charts mutually"
        static let fullExplainZh =
            "開啟後，需對方也同意，才可互相查看詳細八字／紫微盤。可隨時關閉，不會解除合盤。"
        static let fullExplainEn =
            "Both must opt in before either can open detailed 八字 / 紫微 charts. You can turn this off anytime without ending the friendship."
        static let pendingMineZh = "已送出：等待對方同意互相可見命盤"
        static let pendingMineEn = "Waiting for them to agree to mutual chart visibility"
        static let pendingTheirsZh = "對方希望互相可見命盤——你可選擇同意或維持摘要"
        static let pendingTheirsEn = "They asked to share full charts — you can agree or stay on summary"
        static let mutualZh = "雙方同意可見完整命盤"
        static let mutualEn = "Both agreed — full charts visible"
        static let peekCTAZh = "查看對方命盤"
        static let peekCTAEn = "View their chart"
        static let revokeFullZh = "改回只看摘要"
        static let revokeFullEn = "Back to summary only"
        static let freeSummaryNoteZh = "免費合盤同樣顯示完整摘要節奏"
        static let freeSummaryNoteEn = "Free 合盤 still shows the full summary rhythm"
        static let birthHiddenZh = "生辰時地不會顯示給對方"
        static let birthHiddenEn = "Exact birth time and place stay private"
        static let consentChromeZh = "雙方同意可見"
        static let consentChromeEn = "Shared with consent"
    }

    // MARK: - Resolve

    /// Resolve scope from both sides’ full-chart opt-in flags.
    static func resolve(myOptIn: Bool, theirOptIn: Bool) -> HepanVisibilityScope {
        if myOptIn && theirOptIn { return .mutualFull }
        if myOptIn || theirOptIn { return .pendingFull }
        return .summary
    }

    /// Map API `visibility_scope` string (falls back to flag pair).
    static func from(
        apiScope: String?,
        myOptIn: Bool,
        theirOptIn: Bool
    ) -> HepanVisibilityScope {
        if let apiScope, let parsed = HepanVisibilityScope(rawValue: apiScope) {
            return parsed
        }
        return resolve(myOptIn: myOptIn, theirOptIn: theirOptIn)
    }

    /// From a friend list row (NS-119 fields + legacy permissions).
    static func from(friend: FriendListItemDTO) -> HepanVisibilityScope {
        from(
            apiScope: friend.visibilityScope,
            myOptIn: friend.myFullChartOptIn
                || friend.myPermissions.fullChartOptIn,
            theirOptIn: friend.theirFullChartOptIn
                || friend.theirPermissions.fullChartOptIn
        )
    }

    var analyticsValue: String { rawValue }

    func title(language: AppPreferencesStore.Language) -> String {
        language == .en ? SoftCopy.titleEn : SoftCopy.titleZh
    }

    func explain(language: AppPreferencesStore.Language) -> String {
        switch self {
        case .summary:
            return language == .en ? SoftCopy.summaryExplainEn : SoftCopy.summaryExplainZh
        case .pendingFull:
            return language == .en ? SoftCopy.fullExplainEn : SoftCopy.fullExplainZh
        case .mutualFull:
            return language == .en ? SoftCopy.mutualEn : SoftCopy.mutualZh
        }
    }

    /// Sanitize / reject copy that uses banned surveillance framing.
    static func sanitize(_ text: String) -> String {
        var out = text
        for banned in bannedFragments {
            if out.localizedCaseInsensitiveContains(banned) {
                out = out.replacingOccurrences(
                    of: banned,
                    with: "",
                    options: [.caseInsensitive, .diacriticInsensitive]
                )
            }
        }
        return out
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
