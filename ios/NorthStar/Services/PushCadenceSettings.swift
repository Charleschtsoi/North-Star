import Foundation

/// Ethical push cadence preferences (NS-61).
///
/// Defaults: 1 morning push/day, quiet hours 22:00–07:00 local,
/// evening wind-down opt-in for a second calm push (hard cap 2/day).
@MainActor
enum PushCadenceSettings {
    private enum Keys {
        static let eveningWindDown = "northstar.push.eveningWindDown"
        static let eveningHour = "northstar.push.eveningHour"
        static let quietStart = "northstar.push.quietStartHour"
        static let quietEnd = "northstar.push.quietEndHour"
        static let muteUntil = "northstar.push.muteUntil"
    }

    static let defaultQuietStartHour = 22
    static let defaultQuietEndHour = 7
    static let morningHour = 8
    /// Default evening wind-down hour when unset (NS-61 / NS-66).
    static let defaultEveningHour = 20
    static let defaultDailyCap = 1
    static let hardDailyCap = 2

    static let categoryId = "northstar.daily.ethical"
    static let mute24hActionId = "MUTE_24H"
    static let mute7dActionId = "MUTE_7D"

    static var eveningWindDownEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.eveningWindDown) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.eveningWindDown) }
    }

    /// User-chosen local evening notification hour (NS-66). Default 20:00.
    ///
    /// Restricted to `EveningWindDownLibrary.allowedEveningHours` (19–21).
    static var eveningHour: Int {
        get {
            let stored = UserDefaults.standard.object(forKey: Keys.eveningHour) as? Int
            let hour = stored ?? defaultEveningHour
            if EveningWindDownLibrary.allowedEveningHours.contains(hour) {
                return hour
            }
            return defaultEveningHour
        }
        set {
            let clamped = EveningWindDownLibrary.allowedEveningHours.contains(newValue)
                ? newValue
                : defaultEveningHour
            UserDefaults.standard.set(clamped, forKey: Keys.eveningHour)
        }
    }

    /// Display label for the opted-in evening window, e.g. `20:00`.
    static var eveningWindowLabelZh: String {
        String(format: "%02d:00", eveningHour)
    }

    static var quietHoursStartHour: Int {
        get {
            let stored = UserDefaults.standard.object(forKey: Keys.quietStart) as? Int
            return stored ?? defaultQuietStartHour
        }
        set { UserDefaults.standard.set(newValue, forKey: Keys.quietStart) }
    }

    static var quietHoursEndHour: Int {
        get {
            let stored = UserDefaults.standard.object(forKey: Keys.quietEnd) as? Int
            return stored ?? defaultQuietEndHour
        }
        set { UserDefaults.standard.set(newValue, forKey: Keys.quietEnd) }
    }

    /// Local mute expiry; nil means not muted.
    static var muteUntil: Date? {
        get {
            let interval = UserDefaults.standard.double(forKey: Keys.muteUntil)
            guard interval > 0 else { return nil }
            return Date(timeIntervalSince1970: interval)
        }
        set {
            if let newValue {
                UserDefaults.standard.set(newValue.timeIntervalSince1970, forKey: Keys.muteUntil)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.muteUntil)
            }
        }
    }

    static var isMuted: Bool {
        guard let until = muteUntil else { return false }
        return until > Date()
    }

    static func dailyCap(eveningEnabled: Bool = eveningWindDownEnabled) -> Int {
        eveningEnabled ? hardDailyCap : defaultDailyCap
    }

    /// Overnight quiet window (default 22→07): hour ≥ start OR hour < end.
    static func inQuietHours(
        date: Date = Date(),
        calendar: Calendar = .current,
        startHour: Int? = nil,
        endHour: Int? = nil
    ) -> Bool {
        let start = startHour ?? quietHoursStartHour
        let end = endHour ?? quietHoursEndHour
        let hour = calendar.component(.hour, from: date)
        if start == end { return false }
        if start < end {
            return hour >= start && hour < end
        }
        return hour >= start || hour < end
    }

    static func applyMute24h() {
        muteUntil = Date().addingTimeInterval(24 * 60 * 60)
    }

    static func applyMute7d() {
        muteUntil = Date().addingTimeInterval(7 * 24 * 60 * 60)
    }

    static var quietHoursLabelZh: String {
        String(format: "%02d:00–%02d:00", quietHoursStartHour, quietHoursEndHour)
    }
}
