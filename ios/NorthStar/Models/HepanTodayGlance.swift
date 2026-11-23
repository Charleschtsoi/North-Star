import Foundation

/// 合盤 day-bound 「今日相處」 mutual glance (NS-118).
///
/// Finite social ritual: one short dual-system (八字流日 × 紫微流日) lead + ≤1
/// agency tip for the local calendar day, under the active NS-91 lens. Never a
/// ranking feed, FOMO badge strip, or friend’s private Daily dump.
enum HepanTodayGlance {
    /// Analytics — detail glance painted (outside `coreFunnel`).
    static let viewEvent = "hepan_today_view"
    /// Analytics — pair marked 「今日已收」 for the day.
    static let completeEvent = "hepan_today_complete"
    /// Analytics — list Friend-of-the-Day highlight dismissed / snoozed.
    static let listHighlightDismissEvent = "hepan_today_list_highlight_dismiss"

    /// Soft length budget for the lead sentence (~1 short 繁中 line).
    static let maxCharsLead = 64
    /// Agency tip ≤1 short sentence.
    static let maxCharsTip = 40

    /// Forbidden judgment / FOMO / surveillance fragments (AC + NS-51).
    static let bannedFragments: [String] = [
        "大凶",
        "不宜往來",
        "不合婚",
        "不合盤",
        "壞運",
        "worst day",
        "bad day",
        "3 friends",
        "friends have bad",
        "streak",
        "斷簽",
        "錯過",
        "FOMO",
        "red badge",
        "未讀",
        "對方已看",
        "你沒看",
        "保證獲利",
        "治病",
        "會死",
        "命運已定",
    ]

    // MARK: - Soft copy

    enum SoftCopy {
        static let titleZh = "今日相處"
        static let titleEn = "Today together"
        static let completeZh = "今日已收"
        static let completeEn = "Put away for today"
        static let completeCTAZh = "收起今日"
        static let completeCTAEn = "Put today away"
        static let reopenHintZh = "今天已收。需要時再打開。"
        static let reopenHintEn = "Put away for today. Open again only if you want."
        static let freeFullNoteZh = "免費合盤同樣顯示完整今日相處"
        static let freeFullNoteEn = "Free 合盤 still shows the full today glance"
        static let listHighlightTitleZh = "今日可看"
        static let listHighlightTitleEn = "Today’s glance"
        static let listDismissZh = "先略過"
        static let listDismissEn = "Not now"
        static let dualGroundingZh = "八字流日 · 紫微流日"
        static let dualGroundingEn = "BaZi day · Zi Wei day"
    }

    // MARK: - Content

    /// Resolved day-bound glance for one accepted friendship.
    struct Content: Equatable, Sendable, Identifiable {
        /// Stable id: `hepan.today.{dayKey}.{friendId}.{lens}`.
        let id: String
        let dayKey: String
        let friendId: String
        let friendUsername: String
        let lens: HepanRelationshipLens
        /// One lead sentence (繁中 primary).
        let leadZh: String
        let leadEn: String?
        /// Optional ≤1 agency tip.
        let tipZh: String?
        let tipEn: String?
        /// Always true for free 1-friend MVP — no paywall teaser.
        let showsFull: Bool

        var isEmpty: Bool { leadZh.isEmpty }

        func lead(language: AppPreferencesStore.Language) -> String {
            if language == .en, let leadEn, !leadEn.isEmpty {
                return leadEn
            }
            return leadZh
        }

        func tip(language: AppPreferencesStore.Language) -> String? {
            if language == .en {
                if let tipEn, !tipEn.isEmpty { return tipEn }
            }
            return tipZh.flatMap { $0.isEmpty ? nil : $0 }
        }
    }

    /// List highlight — at most one accepted friend per local day.
    struct ListHighlight: Equatable, Sendable {
        let dayKey: String
        let friendId: String
        let friendUsername: String
        let leadZh: String
    }

    // MARK: - Resolve

    /// Build day-bound mutual glance from dual compare + lens (template bank).
    ///
    /// Uses the pair’s dual scores as a soft transit proxy under the active lens.
    /// Does **not** leak another person’s private Daily card verbatim.
    static func resolve(
        compare: CompatibilityCompareDTO,
        friendId: String,
        friendUsername: String,
        lens: HepanRelationshipLens = .default,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Content {
        let dayKey = dayKey(for: now, calendar: calendar)
        let seed = abs("\(dayKey)|\(friendId)|\(lens.rawValue)".hashValue)
        let (leadZh, leadEn) = leadPair(
            compare: compare,
            lens: lens,
            friendUsername: friendUsername,
            seed: seed
        )
        let (tipZh, tipEn) = tipPair(lens: lens, seed: seed &+ 11)

        return Content(
            id: "hepan.today.\(dayKey).\(friendId).\(lens.rawValue)",
            dayKey: dayKey,
            friendId: friendId,
            friendUsername: friendUsername,
            lens: lens,
            leadZh: clamp(sanitize(leadZh), maxChars: maxCharsLead),
            leadEn: clamp(sanitize(leadEn), maxChars: maxCharsLead),
            tipZh: clamp(sanitize(tipZh), maxChars: maxCharsTip),
            tipEn: clamp(sanitize(tipEn), maxChars: maxCharsTip),
            showsFull: true
        )
    }

    /// Pick at most one calm “today” highlight among accepted friends.
    ///
    /// Deterministic Friend-of-the-Day rotation by `dayKey` — never ranks by
    /// “worst day,” never paints red unread badges.
    static func listHighlight(
        friends: [FriendListItemDTO],
        compareProvider: (FriendListItemDTO) -> CompatibilityCompareDTO?,
        lensProvider: (String) -> HepanRelationshipLens = { _ in .default },
        now: Date = Date(),
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> ListHighlight? {
        let dayKey = dayKey(for: now, calendar: calendar)
        if isListHighlightDismissed(dayKey: dayKey, defaults: defaults) {
            return nil
        }
        let accepted = friends.filter(\.canCompare)
        guard !accepted.isEmpty else { return nil }

        let ordered = accepted.sorted { $0.userId < $1.userId }
        let index = abs(dayKey.hashValue) % ordered.count
        let friend = ordered[index]
        guard let compare = compareProvider(friend) else {
            // Still surface a calm doorway without scores when compare is lazy.
            return ListHighlight(
                dayKey: dayKey,
                friendId: friend.userId,
                friendUsername: friend.username,
                leadZh: "今天和 @\(friend.username) 留一句輕的相處提醒。"
            )
        }
        let content = resolve(
            compare: compare,
            friendId: friend.userId,
            friendUsername: friend.username,
            lens: lensProvider(friend.userId),
            now: now,
            calendar: calendar
        )
        return ListHighlight(
            dayKey: content.dayKey,
            friendId: content.friendId,
            friendUsername: content.friendUsername,
            leadZh: content.leadZh
        )
    }

    // MARK: - Day key / read state

    /// Local calendar day key aligned with NS-113 / NS-67 (`YYYY-MM-DD`).
    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        LocalCalendarDayStore.dayKey(for: date, calendar: calendar)
    }

    private static let readPrefix = "northstar.hepan.today.read."
    private static let listDismissPrefix = "northstar.hepan.today.listDismiss."

    static func isRead(
        friendId: String,
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.bool(forKey: readPrefix + dayKey + "." + friendId)
    }

    /// Persist 「今日已收」 for this pair + day. Idempotent.
    @discardableResult
    static func markRead(
        friendId: String,
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        let key = readPrefix + dayKey + "." + friendId
        if defaults.bool(forKey: key) { return true }
        defaults.set(true, forKey: key)
        return true
    }

    static func isListHighlightDismissed(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.bool(forKey: listDismissPrefix + dayKey)
    }

    /// Snooze list highlight until next local day (never a red badge).
    @discardableResult
    static func dismissListHighlight(
        dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.set(true, forKey: listDismissPrefix + dayKey)
        return true
    }

    /// Whether detail should show the completed glance chrome.
    static func shouldPresentComplete(
        isRead: Bool,
        userExpanded: Bool
    ) -> Bool {
        isRead && !userExpanded
    }

    // MARK: - Ban / sanitize

    static func containsBannedFragment(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedFragments.contains { frag in
            lower.contains(frag.lowercased())
        }
    }

    static func sanitize(_ text: String) -> String {
        var result = text
        for fragment in bannedFragments where result.localizedCaseInsensitiveContains(fragment) {
            result = result.replacingOccurrences(
                of: fragment,
                with: "",
                options: [.caseInsensitive, .diacriticInsensitive]
            )
        }
        return result
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func clamp(_ text: String, maxChars: Int) -> String {
        guard text.count > maxChars else { return text }
        let idx = text.index(text.startIndex, offsetBy: maxChars)
        return String(text[..<idx]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Template banks (八字流日 × 紫微流日 under lens)

    private static func leadPair(
        compare: CompatibilityCompareDTO,
        lens: HepanRelationshipLens,
        friendUsername: String,
        seed: Int
    ) -> (String, String) {
        let bazi = compare.baziScore
        let ziwei = compare.ziweiScore
        let delta = abs(bazi - ziwei)
        let name = friendUsername

        // Soft dual transit proxy: aligned vs paced differently.
        if delta <= 8 {
            let variants: [(String, String)] = [
                (
                    "今天八字流日與紫微流日步調接近——和 @\(name) 留一句輕的確認就好。",
                    "BaZi and Zi Wei day paces align — leave @\(name) one light check-in."
                ),
                (
                    "雙盤今日同頻。和 @\(name) 一起選一件小事就夠，不用比誰更快。",
                    "Dual charts feel in sync today. Pick one small thing with @\(name) — no race."
                ),
            ]
            return variants[seed % variants.count]
        }

        if bazi >= ziwei {
            switch lens {
            case .friendship:
                return (
                    "八字流日偏催一點節奏；紫微流日偏慢半拍——和 @\(name) 先約一個輕鬆時間點。",
                    "BaZi day pushes pace; Zi Wei day softens — set one easy time with @\(name)."
                )
            case .love:
                return (
                    "八字流日想快說；紫微流日想先安——和 @\(name) 選一句溫和的話就好。",
                    "BaZi day wants words sooner; Zi Wei day wants calm — one kind line with @\(name)."
                )
            case .career:
                return (
                    "八字流日偏推進；紫微流日偏整理——和 @\(name) 只排一件可完成的小事。",
                    "BaZi day pushes forward; Zi Wei day sorts — one finishable item with @\(name)."
                )
            }
        }

        switch lens {
        case .friendship:
            return (
                "紫微流日宮位偏留意空間；八字流日仍可一起——和 @\(name) 問一句近況即可。",
                "Zi Wei day favors space; BaZi day still connects — one gentle check with @\(name)."
            )
        case .love:
            return (
                "紫微流日偏慢半拍；八字流日可陪——和 @\(name) 先聽一句，再決定要不要回應。",
                "Zi Wei day slows half a beat; BaZi can stay — listen once with @\(name), then choose."
            )
        case .career:
            return (
                "紫微流日偏收斂；八字流日仍可協作——和 @\(name) 對齊一件今天能放下的事。",
                "Zi Wei day contracts; BaZi still collaborates — align one releasable task with @\(name)."
            )
        }
    }

    private static func tipPair(
        lens: HepanRelationshipLens,
        seed: Int
    ) -> (String, String) {
        let tips: [(String, String)]
        switch lens {
        case .friendship:
            tips = [
                ("今天可選：一句問候，不必交代全部。", "Optional: one hello — no full debrief."),
                ("今天可選：一起散步或線上靜靜待一會兒。", "Optional: a walk or quiet presence online."),
            ]
        case .love:
            tips = [
                ("今天可選：先聽完再說一次「我懂了」。", "Optional: finish listening, then say “I hear you.”"),
                ("今天可選：把力氣留給溫柔的一句。", "Optional: save energy for one kind sentence."),
            ]
        case .career:
            tips = [
                ("今天可選：只對齊一件交付，其餘明天再說。", "Optional: align one deliverable — rest waits."),
                ("今天可選：用文字確認時程，少開會。", "Optional: confirm timing in text — fewer meetings."),
            ]
        }
        return tips[seed % tips.count]
    }
}
