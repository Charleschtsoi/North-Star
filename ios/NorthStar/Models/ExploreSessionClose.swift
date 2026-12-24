import Foundation

/// Shared finite micro-lesson close for Explore explain surfaces (NS-149).
///
/// Primary 「這一頁夠了」 ends *this page* and returns to the entry context —
/// Daily chip, Explore landing, 命盤 chart tap, or mid-path lesson resume —
/// without auto-opening the next lesson. Complements path 「學完了」 (NS-68)
/// and Daily 「今日已讀」 (NS-78); does not replace them.
enum ExploreSessionClose {
    /// Where the explain surface was opened from — drives dismiss destination.
    enum EntryContext: String, Equatable, Sendable, CaseIterable {
        case daily
        case explore
        case chart
        case lesson

        var analyticsValue: String { rawValue }
    }

    /// Stable surface ids for telemetry (`surface` property).
    enum Surface: String, Equatable, Sendable, CaseIterable {
        case glossary
        case dailyTerm = "daily_term"
        case bridge
        case lesson
        case locate

        var analyticsValue: String { rawValue }
    }

    enum SoftCopy {
        static let enoughZh = "這一頁夠了"
        static let enoughEn = "This page is enough"
        /// Allowed calm alternate (agency tone).
        static let enoughAltZh = "先這樣就好"
        static let enoughAltEn = "This is enough for now"
        static let curiosityZh = "下一個好奇"
        static let curiosityEn = "Another curiosity"
        static let curiosityDismissZh = "先這樣"
        static let curiosityDismissEn = "That's enough"

        static func enough(language: AppPreferencesStore.Language) -> String {
            language == .en ? enoughEn : enoughZh
        }

        static func curiosity(language: AppPreferencesStore.Language) -> String {
            language == .en ? curiosityEn : curiosityZh
        }

        static func curiosityDismiss(language: AppPreferencesStore.Language) -> String {
            language == .en ? curiosityDismissEn : curiosityDismissZh
        }
    }

    /// Fragments banned on close chrome (guilt / FOMO / gamification).
    static let bannedFragments: [String] = [
        "別放棄",
        "今日未完成",
        "還沒完成",
        "only 2 left",
        "unread",
        "XP",
        "streak",
        "leaderboard",
        "進度條",
        "你放棄了",
        "abandoned",
    ]

    static func containsBannedFragment(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return bannedFragments.contains { fragment in
            text.contains(fragment) || lowered.contains(fragment.lowercased())
        }
    }

    static func isCopySafe(_ text: String) -> Bool {
        !containsBannedFragment(text)
    }

    /// Whole seconds since open — for time-to-close telemetry (never shown in UI).
    static func elapsedSeconds(since openedAt: Date, now: Date = Date()) -> Int {
        max(0, Int(now.timeIntervalSince(openedAt).rounded(.down)))
    }

    /// SoftCopy used by every primary close button must stay agency / calm.
    static var primaryCopyIsSafe: Bool {
        isCopySafe(SoftCopy.enoughZh)
            && isCopySafe(SoftCopy.enoughEn)
            && isCopySafe(SoftCopy.enoughAltZh)
            && isCopySafe(SoftCopy.curiosityZh)
    }
}
