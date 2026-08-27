import Foundation

/// 定盤輔助 payload — current + adjacent 時辰 chart summaries (NS-23).
struct DingpanAssistResponse: Codable, Equatable, Sendable {
    let version: Int
    let schema: String
    let algorithm: String
    let centerShichenIndex: Int
    let centerShichenBranch: String
    let variants: [DingpanVariant]

    enum CodingKeys: String, CodingKey {
        case version, schema, algorithm, variants
        case centerShichenIndex = "center_shichen_index"
        case centerShichenBranch = "center_shichen_branch"
    }
}

struct DingpanVariant: Codable, Equatable, Identifiable, Sendable {
    let offset: Int
    let shichenIndex: Int
    let shichenBranch: String
    let hour: Int
    let minute: Int
    let mingGongBranch: String
    let mingGongStars: [String]
    let shenGongBranch: String
    let wuxingJu: String?
    let dayMaster: String
    let identitySummary: String
    let isCurrent: Bool
    let changes: DingpanChanges

    var id: Int { offset }

    var mingStarsLabelZh: String {
        mingGongStars.isEmpty ? "—" : mingGongStars.joined(separator: "·")
    }

    var hasHighlight: Bool {
        changes.mingGongChanged || changes.mingStarsChanged
    }

    enum CodingKeys: String, CodingKey {
        case offset, hour, minute, changes
        case shichenIndex = "shichen_index"
        case shichenBranch = "shichen_branch"
        case mingGongBranch = "ming_gong_branch"
        case mingGongStars = "ming_gong_stars"
        case shenGongBranch = "shen_gong_branch"
        case wuxingJu = "wuxing_ju"
        case dayMaster = "day_master"
        case identitySummary = "identity_summary"
        case isCurrent = "is_current"
    }
}

struct DingpanChanges: Codable, Equatable, Sendable {
    let mingGongChanged: Bool
    let mingStarsChanged: Bool
    let mingStarsAdded: [String]
    let mingStarsRemoved: [String]

    enum CodingKeys: String, CodingKey {
        case mingGongChanged = "ming_gong_changed"
        case mingStarsChanged = "ming_stars_changed"
        case mingStarsAdded = "ming_stars_added"
        case mingStarsRemoved = "ming_stars_removed"
    }
}

/// Pure helpers for 定盤輔助 adjacency + confirm (unit-tested; works offline).
enum DingpanAssistLogic {
    /// Previous / current / next 時辰 wrapping 子↔亥.
    static func adjacentShichen(around center: Shichen) -> (prev: Shichen, current: Shichen, next: Shichen) {
        let all = Shichen.all
        let idx = center.id
        let prev = all[(idx - 1 + 12) % 12]
        let next = all[(idx + 1) % 12]
        return (prev, center, next)
    }

    /// Offline skeleton variants when API is unreachable — still lets the user confirm a 時辰.
    static func offlineSkeletonVariants(selected: Shichen, hour: Int, minute: Int) -> [DingpanOfflineVariant] {
        let adj = adjacentShichen(around: selected)
        return [
            DingpanOfflineVariant(offset: -1, shichen: adj.prev, hour: adj.prev.representativeHour, minute: 0, isCurrent: false),
            DingpanOfflineVariant(offset: 0, shichen: adj.current, hour: hour, minute: minute, isCurrent: true),
            DingpanOfflineVariant(offset: 1, shichen: adj.next, hour: adj.next.representativeHour, minute: 0, isCurrent: false),
        ]
    }

    /// Apply a confirmed variant onto mutable birth clock fields.
    static func confirmedClock(hour: Int, minute: Int) -> (hour: Int, minute: Int, precision: BirthTimePrecisionKind) {
        let clampedHour = ((hour % 24) + 24) % 24
        let clampedMinute = min(max(minute, 0), 59)
        let precision: BirthTimePrecisionKind = clampedMinute == 0 ? .shichen : .exact
        return (clampedHour, clampedMinute, precision)
    }
}

struct DingpanOfflineVariant: Identifiable, Equatable, Sendable {
    let offset: Int
    let shichen: Shichen
    let hour: Int
    let minute: Int
    let isCurrent: Bool

    var id: Int { offset }
}
