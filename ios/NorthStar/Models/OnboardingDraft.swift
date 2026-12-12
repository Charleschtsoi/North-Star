import Foundation

/// Persisted mid-onboarding birth-capture draft (NS-122).
///
/// Survives app kill before ``hasCompletedOnboarding``. Kept on-device only —
/// no account / cloud sync. Cleared on successful finish or 「重新開始」.
struct OnboardingDraft: Equatable, Sendable, Codable {
    /// Display name (may be empty until typed).
    var displayName: String
    /// ``male`` / ``female`` / empty until picked.
    var gender: String
    /// ``solar`` or ``lunar``.
    var calendarKind: String
    /// Solar birth date as seconds since reference date (UTC-agnostic civil day).
    var birthDateEpoch: Double
    var lunarYear: Int
    var lunarMonth: Int
    var lunarDay: Int
    var isLeapMonth: Bool
    /// ``BirthTimePrecisionKind`` raw value.
    var timePrecision: String
    var birthHour: Int
    var birthMinute: Int
    /// ``Shichen.id`` (0…11).
    var shichenId: Int
    /// ``BirthCity.id`` preset key (or ``unknown``).
    var cityId: String
    /// ``BirthPlacePrecisionKind`` raw value (NS-137).
    var placePrecision: String
    /// Last meaningful onboarding step index (2…6 capture; clamped on load).
    var lastStep: Int
    /// When the draft was last written (ISO-8601).
    var updatedAt: String

    /// Capture steps eligible for resume (Date…Gender…Time…City…定盤). Splash/Welcome never resume.
    /// NS-123 — Date is step 2; Gender is step 3 (after birth date).
    static let minResumeStep = 2
    /// 定盤 is the last birth-capture step before dual-chart reveal.
    static let maxResumeStep = 6

    /// Clamp an arbitrary step into the resumable capture band.
    static func clampedStep(_ step: Int) -> Int {
        min(max(step, minResumeStep), maxResumeStep)
    }
}

/// Localization keys for mid-onboarding draft resume chrome (NS-122).
enum OnboardingDraftKeys {
    static let headline = "onboarding_draft.headline"
    static let supporting = "onboarding_draft.supporting"
    static let primaryCTA = "onboarding_draft.primary_cta"
    static let restartCTA = "onboarding_draft.restart_cta"

    static let all: [String] = [headline, supporting, primaryCTA, restartCTA]
}

/// 繁中 primary / EN secondary strings for 「接著排盤」 (NS-122).
enum OnboardingDraftL10n {
    private static let zhHant: [String: String] = [
        OnboardingDraftKeys.headline: "接著排盤",
        OnboardingDraftKeys.supporting: "你留了一點出生資料——想繼續就從離開的那一步走。",
        OnboardingDraftKeys.primaryCTA: "接著排盤",
        OnboardingDraftKeys.restartCTA: "重新開始",
    ]

    private static let en: [String: String] = [
        OnboardingDraftKeys.headline: "Continue chart setup",
        OnboardingDraftKeys.supporting: "Your birth details are still here — pick up where you left off.",
        OnboardingDraftKeys.primaryCTA: "Continue setup",
        OnboardingDraftKeys.restartCTA: "Start over",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }
}

/// Local persistence for one in-progress onboarding draft (NS-122).
///
/// Written when the user advances past Welcome. Cleared on finish / restart.
/// Never requires Sign in with Apple.
enum OnboardingDraftStore {
    private static let draftKey = "northstar.onboarding.inProgressDraft"

    /// Banned guilt / FOMO / permission-pressure fragments on resume chrome.
    static let bannedFragments: [String] = [
        "你上次放棄了",
        "你放棄了",
        "錯過就",
        "再不排盤",
        "命運將過期",
        "請登入才能繼續",
        "必須登入",
        "通知權限",
        "開啟通知",
        "邀請好友",
        "大凶",
        "streak",
        "FOMO",
        "XP",
    ]

    static func isCopySafe(_ text: String) -> Bool {
        !bannedFragments.contains { text.contains($0) }
    }

    /// Current draft, if any.
    static func draft(defaults: UserDefaults = .standard) -> OnboardingDraft? {
        guard let data = defaults.data(forKey: draftKey) else { return nil }
        guard var decoded = try? JSONDecoder().decode(OnboardingDraft.self, from: data) else {
            // NS-137 — tolerate pre-placePrecision drafts via soft decode path.
            guard var legacy = try? decodeLegacyDraft(data) else { return nil }
            legacy.lastStep = OnboardingDraft.clampedStep(legacy.lastStep)
            return legacy
        }
        if decoded.placePrecision.isEmpty {
            decoded.placePrecision = BirthPlacePrecisionKind.unknown.rawValue
        }
        decoded.lastStep = OnboardingDraft.clampedStep(decoded.lastStep)
        return decoded
    }

    /// Soft-migrate drafts saved before ``placePrecision`` existed.
    private static func decodeLegacyDraft(_ data: Data) -> OnboardingDraft? {
        struct Legacy: Codable {
            var displayName: String
            var gender: String
            var calendarKind: String
            var birthDateEpoch: Double
            var lunarYear: Int
            var lunarMonth: Int
            var lunarDay: Int
            var isLeapMonth: Bool
            var timePrecision: String
            var birthHour: Int
            var birthMinute: Int
            var shichenId: Int
            var cityId: String
            var lastStep: Int
            var updatedAt: String
        }
        guard let legacy = try? JSONDecoder().decode(Legacy.self, from: data) else { return nil }
        let precision: String
        if legacy.cityId == BirthCity.unknown.id || legacy.cityId.isEmpty {
            precision = BirthPlacePrecisionKind.unknown.rawValue
        } else {
            precision = BirthPlacePrecisionKind.exact.rawValue
        }
        return OnboardingDraft(
            displayName: legacy.displayName,
            gender: legacy.gender,
            calendarKind: legacy.calendarKind,
            birthDateEpoch: legacy.birthDateEpoch,
            lunarYear: legacy.lunarYear,
            lunarMonth: legacy.lunarMonth,
            lunarDay: legacy.lunarDay,
            isLeapMonth: legacy.isLeapMonth,
            timePrecision: legacy.timePrecision,
            birthHour: legacy.birthHour,
            birthMinute: legacy.birthMinute,
            shichenId: legacy.shichenId,
            cityId: legacy.cityId.isEmpty ? BirthCity.unknown.id : legacy.cityId,
            placePrecision: precision,
            lastStep: legacy.lastStep,
            updatedAt: legacy.updatedAt
        )
    }

    static func hasDraft(defaults: UserDefaults = .standard) -> Bool {
        draft(defaults: defaults) != nil
    }

    /// Whether cold launch should present the resume surface.
    ///
    /// Requires an existing draft and no completed onboarding profile flag
    /// (caller passes ``hasCompletedOnboarding`` from SwiftData).
    static func shouldOfferResume(
        hasCompletedOnboarding: Bool,
        defaults: UserDefaults = .standard
    ) -> Bool {
        !hasCompletedOnboarding && hasDraft(defaults: defaults)
    }

    /// Persist / overwrite the single draft pointer.
    static func save(_ draft: OnboardingDraft, defaults: UserDefaults = .standard) {
        var copy = draft
        copy.lastStep = OnboardingDraft.clampedStep(copy.lastStep)
        if copy.updatedAt.isEmpty {
            copy.updatedAt = ISO8601DateFormatter().string(from: Date())
        }
        guard let data = try? JSONEncoder().encode(copy) else { return }
        defaults.set(data, forKey: draftKey)
    }

    /// Build + save from live onboarding field state.
    static func save(
        displayName: String,
        gender: String,
        calendarKind: BirthCalendarKind,
        birthDate: Date,
        lunarYear: Int,
        lunarMonth: Int,
        lunarDay: Int,
        isLeapMonth: Bool,
        timePrecision: BirthTimePrecisionKind,
        birthHour: Int,
        birthMinute: Int,
        shichen: Shichen,
        city: BirthCity,
        placePrecision: BirthPlacePrecisionKind,
        lastStep: Int,
        defaults: UserDefaults = .standard,
        now: Date = Date()
    ) {
        let payload = OnboardingDraft(
            displayName: displayName,
            gender: gender,
            calendarKind: calendarKind.rawValue,
            birthDateEpoch: birthDate.timeIntervalSinceReferenceDate,
            lunarYear: lunarYear,
            lunarMonth: lunarMonth,
            lunarDay: lunarDay,
            isLeapMonth: isLeapMonth,
            timePrecision: timePrecision.rawValue,
            birthHour: birthHour,
            birthMinute: birthMinute,
            shichenId: shichen.id,
            cityId: city.id,
            placePrecision: placePrecision.rawValue,
            lastStep: OnboardingDraft.clampedStep(lastStep),
            updatedAt: ISO8601DateFormatter().string(from: now)
        )
        save(payload, defaults: defaults)
    }

    /// Clear draft (successful finish or 「重新開始」).
    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: draftKey)
    }

    /// Alias — restart path never guilt-trips.
    static func discard(defaults: UserDefaults = .standard) {
        clear(defaults: defaults)
    }

    /// Resolve city preset from draft (unknown sentinel or curated; never invent a silent city).
    static func resolveCity(id: String) -> BirthCity {
        if id == BirthCity.unknown.id { return .unknown }
        return BirthCity.presets.first(where: { $0.id == id }) ?? .unknown
    }

    /// Resolve place precision from draft (defaults to unknown for honesty).
    static func resolvePlacePrecision(raw: String?) -> BirthPlacePrecisionKind {
        BirthPlaceHonestyPolicy.kind(from: raw)
    }

    /// Resolve 時辰 from draft id.
    static func resolveShichen(id: Int) -> Shichen {
        Shichen.all.first(where: { $0.id == id }) ?? Shichen.containing(hour: 12)
    }

    /// Reset store (tests).
    static func reset(defaults: UserDefaults = .standard) {
        clear(defaults: defaults)
    }
}
