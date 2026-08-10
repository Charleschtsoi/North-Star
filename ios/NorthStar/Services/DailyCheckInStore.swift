import Foundation

/// Local streak / check-in persistence (no backend required).
enum DailyCheckInStore {
    private static let dayKey = "northstar.daily.checkedDay"
    private static let streakKey = "northstar.daily.streak"

    private static var dayFormatter: DateFormatter {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }

    static func todayKey(for date: Date = .now) -> String {
        dayFormatter.string(from: date)
    }

    static func hasCheckedIn(on date: Date = .now) -> Bool {
        UserDefaults.standard.string(forKey: dayKey) == todayKey(for: date)
    }

    static var streak: Int {
        UserDefaults.standard.integer(forKey: streakKey)
    }

    @discardableResult
    static func checkIn(on date: Date = .now) -> Int {
        let key = todayKey(for: date)
        let defaults = UserDefaults.standard
        if defaults.string(forKey: dayKey) == key {
            return defaults.integer(forKey: streakKey)
        }

        var next = 1
        if let previous = defaults.string(forKey: dayKey),
           let prevDate = dayFormatter.date(from: previous),
           let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: date),
           dayFormatter.string(from: prevDate) == dayFormatter.string(from: yesterday) {
            next = max(1, defaults.integer(forKey: streakKey) + 1)
        }

        defaults.set(key, forKey: dayKey)
        defaults.set(next, forKey: streakKey)
        return next
    }
}
