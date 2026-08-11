import Foundation

/// Remembers recent push practice-lines per natal 八字 so copy does not feel recycled within a window.
enum NotificationCopyStore {
    static let windowDays = 30
    private static let storageKey = "northstar.daily.notificationBodies.v2"

    struct Entry: Codable, Equatable {
        let day: String
        /// Full notification body (for debugging / exact match).
        let body: String
        /// Practice-line key used for similarity anti-repeat (excludes 流日).
        let lineKey: String
    }

    /// Stable key for one natal chart (四柱).
    static func fingerprint(natal: NatalBaZi) -> String {
        [natal.yearLabel, natal.monthLabel, natal.dayLabel, natal.hourLabel].joined(separator: "|")
    }

    /// Bodies / line keys already used for this natal inside the rolling window ending at `date`.
    static func entry(
        fingerprint: String,
        on day: Date,
        defaults: UserDefaults = .standard
    ) -> Entry? {
        let key = dayKey(day)
        return load(defaults)[fingerprint, default: []].first { $0.day == key }
    }

    static func recentLineKeys(
        fingerprint: String,
        relativeTo date: Date,
        windowDays: Int = windowDays,
        defaults: UserDefaults = .standard
    ) -> Set<String> {
        Set(entries(fingerprint: fingerprint, relativeTo: date, windowDays: windowDays, defaults: defaults).map(\.lineKey))
    }

    static func recentBodies(
        fingerprint: String,
        relativeTo date: Date,
        windowDays: Int = windowDays,
        defaults: UserDefaults = .standard
    ) -> Set<String> {
        Set(entries(fingerprint: fingerprint, relativeTo: date, windowDays: windowDays, defaults: defaults).map(\.body))
    }

    static func record(
        fingerprint: String,
        day: Date,
        body: String,
        lineKey: String,
        defaults: UserDefaults = .standard
    ) {
        var all = load(defaults)
        var list = all[fingerprint, default: []]
        let key = dayKey(day)
        list.removeAll { $0.day == key }
        list.append(Entry(day: key, body: body, lineKey: lineKey))
        let cutoff = dayKey(daysBefore: windowDays + 5, from: day)
        list = list.filter { $0.day >= cutoff }
        all[fingerprint] = list
        save(all, defaults: defaults)
    }

    /// Test helper.
    static func reset(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
        defaults.removeObject(forKey: "northstar.daily.notificationBodies.v1")
    }

    private static func entries(
        fingerprint: String,
        relativeTo date: Date,
        windowDays: Int,
        defaults: UserDefaults
    ) -> [Entry] {
        let cutoff = dayKey(daysBefore: windowDays, from: date)
        let today = dayKey(date)
        return load(defaults)[fingerprint, default: []]
            .filter { $0.day >= cutoff && $0.day <= today }
    }

    private static func load(_ defaults: UserDefaults) -> [String: [Entry]] {
        guard let data = defaults.data(forKey: storageKey) else { return [:] }
        return (try? JSONDecoder().decode([String: [Entry]].self, from: data)) ?? [:]
    }

    private static func save(_ value: [String: [Entry]], defaults: UserDefaults) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: storageKey)
    }

    private static func dayKey(_ date: Date) -> String {
        var beijing = Calendar(identifier: .gregorian)
        beijing.timeZone = TimeZone(identifier: "Asia/Shanghai")
            ?? TimeZone(secondsFromGMT: 8 * 3600)!
        let f = DateFormatter()
        f.calendar = beijing
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = beijing.timeZone
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    private static func dayKey(daysBefore: Int, from date: Date) -> String {
        var beijing = Calendar(identifier: .gregorian)
        beijing.timeZone = TimeZone(identifier: "Asia/Shanghai")
            ?? TimeZone(secondsFromGMT: 8 * 3600)!
        let shifted = beijing.date(byAdding: .day, value: -daysBefore, to: date) ?? date
        return dayKey(shifted)
    }
}
