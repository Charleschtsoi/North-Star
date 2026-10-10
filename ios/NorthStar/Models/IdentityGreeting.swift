import Foundation

/// Daypart bucket for the personalized identity greeting (NS-63).
///
/// Local-hour windows (civil clock): morning 05–11, afternoon 12–17, evening otherwise.
enum IdentityGreetingDaypart: String, Equatable, Sendable, CaseIterable {
    case morning
    case afternoon
    case evening

    /// Localization key for this daypart label (繁中 / EN tables).
    var localizationKey: String {
        "identity_greeting.daypart.\(rawValue)"
    }

    /// Resolve daypart from a 0…23 hour-of-day.
    static func resolve(hour: Int) -> IdentityGreetingDaypart {
        switch hour {
        case 5..<12:
            return .morning
        case 12..<18:
            return .afternoon
        default:
            return .evening
        }
    }

    /// Resolve daypart from a calendar date (defaults to current local calendar).
    static func resolve(date: Date = Date(), calendar: Calendar = .current) -> IdentityGreetingDaypart {
        resolve(hour: calendar.component(.hour, from: date))
    }
}

/// String-catalog style keys + 繁中 / EN values for identity greetings (NS-63).
///
/// Keys are stable for future `.xcstrings` migration; values live here so Linux
/// smoke tests and XCTest can assert without a compiled String Catalog.
enum IdentityGreetingKeys {
    static let daypartMorning = "identity_greeting.daypart.morning"
    static let daypartAfternoon = "identity_greeting.daypart.afternoon"
    static let daypartEvening = "identity_greeting.daypart.evening"
    /// Format: `{daypart}，{identity}` → 「早安，壬水 · 紫微天府」.
    static let formatWithIdentity = "identity_greeting.format.with_identity"
    /// Daypart-only fallback when no chart identity is ready yet.
    static let formatDaypartOnly = "identity_greeting.format.daypart_only"

    /// All keys required by acceptance (繁中 + EN tables must cover each).
    static let all: [String] = [
        daypartMorning,
        daypartAfternoon,
        daypartEvening,
        formatWithIdentity,
        formatDaypartOnly,
    ]
}

/// Bilingual lookup for identity-greeting localization keys (繁中 primary).
enum IdentityGreetingL10n {
    private static let zhHant: [String: String] = [
        IdentityGreetingKeys.daypartMorning: "早安",
        IdentityGreetingKeys.daypartAfternoon: "午安",
        IdentityGreetingKeys.daypartEvening: "晚安",
        IdentityGreetingKeys.formatWithIdentity: "%@，%@",
        IdentityGreetingKeys.formatDaypartOnly: "%@",
    ]

    private static let en: [String: String] = [
        IdentityGreetingKeys.daypartMorning: "Good morning",
        IdentityGreetingKeys.daypartAfternoon: "Good afternoon",
        IdentityGreetingKeys.daypartEvening: "Good evening",
        IdentityGreetingKeys.formatWithIdentity: "%@, %@",
        IdentityGreetingKeys.formatDaypartOnly: "%@",
    ]

    /// Localized string for `key` in Traditional Chinese or English.
    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }

    /// Daypart label for the active language.
    static func daypartLabel(
        _ daypart: IdentityGreetingDaypart,
        language: AppPreferencesStore.Language = .zhHant
    ) -> String {
        string(daypart.localizationKey, language: language)
    }
}

/// Presentation model for the reusable 日主·命宮 identity greeting (NS-63).
///
/// Example: 「早安，壬水 · 紫微天府」. Falls back to a single-system identity line
/// when only 八字 or only 紫微 is ready; never labels identities as unlucky.
struct IdentityGreetingModel: Equatable, Sendable {
    let daypart: IdentityGreetingDaypart
    /// Identity fragment after the daypart, e.g. `壬水 · 紫微天府` or `壬水`.
    /// `nil` when neither system has usable identity yet.
    let identityFragment: String?
    /// Surfaces that host this greeting (Home / Daily / Profile).
    static let reusableSurfaces = ["home", "daily", "profile"]

    /// Product-spec example line (繁中 morning + dual identity).
    static let productSpecExampleZh = "早安，壬水 · 紫微天府"

    /// Build a greeting from cached dual identity (+ optional partial overrides).
    ///
    /// Fallback rules:
    /// - Both systems ready (`hasMingGongStars`): 「{日主} · {命宮主星}」
    /// - 八字 only: day master alone (omit 「· 命宮」 placeholder)
    /// - 紫微 only (`dayMaster` empty, stars present): 命宮主星 joined
    /// - Neither: `identityFragment == nil` (daypart-only line)
    static func resolve(
        identity: DualIdentitySummary?,
        dayMaster: String? = nil,
        mingGongStars: [String]? = nil,
        date: Date = Date(),
        calendar: Calendar = .current
    ) -> IdentityGreetingModel {
        let daypart = IdentityGreetingDaypart.resolve(date: date, calendar: calendar)
        let fragment = identityFragment(
            identity: identity,
            dayMaster: dayMaster,
            mingGongStars: mingGongStars
        )
        return IdentityGreetingModel(daypart: daypart, identityFragment: fragment)
    }

    /// Display line for the requested language.
    func displayLine(language: AppPreferencesStore.Language = .zhHant) -> String {
        let daypartLabel = IdentityGreetingL10n.daypartLabel(daypart, language: language)
        if let identityFragment, !identityFragment.isEmpty {
            let format = IdentityGreetingL10n.string(
                IdentityGreetingKeys.formatWithIdentity,
                language: language
            )
            return String(format: format, daypartLabel, identityFragment)
        }
        let format = IdentityGreetingL10n.string(
            IdentityGreetingKeys.formatDaypartOnly,
            language: language
        )
        return String(format: format, daypartLabel)
    }

    /// 繁體中文 display line (primary UI copy).
    var lineZh: String { displayLine(language: .zhHant) }

    /// English display line (secondary).
    var lineEn: String { displayLine(language: .en) }

    // MARK: - Identity fragment

    /// Compose the identity fragment with graceful single-system fallbacks.
    static func identityFragment(
        identity: DualIdentitySummary?,
        dayMaster: String? = nil,
        mingGongStars: [String]? = nil
    ) -> String? {
        let dmRaw = (dayMaster ?? identity?.dayMaster ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let stars = mingGongStars ?? identity?.mingGongStars ?? []
        let cleanedStars = stars
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let hasMing = identity?.hasMingGongStars == true || !cleanedStars.isEmpty

        if !dmRaw.isEmpty && hasMing {
            return DualIdentitySummary.format(dayMaster: dmRaw, mingGongStars: cleanedStars)
        }
        if !dmRaw.isEmpty {
            // 八字-only: warm greeting without 「· 命宮」 placeholder.
            return dmRaw
        }
        if hasMing {
            // 紫微-only: 命宮主星 joined (e.g. 「紫微天府」).
            return DualIdentitySummary.mingLabel(from: cleanedStars)
        }
        return nil
    }
}
