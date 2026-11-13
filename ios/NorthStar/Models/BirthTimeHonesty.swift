import Foundation

/// NS-108 — honest 「時辰不詳 / 不確定」 policy (no silent fake precision).
///
/// Engines that still need a clock receive a documented sentinel hour; UI never
/// presents that sentinel as the user's chosen birth time.
enum BirthTimeHonestyPolicy {
    /// Internal placeholder hour when precision is ``unknown`` (noon civil).
    /// Never display this as a selected 時辰 / exact clock in product UI.
    static let enginePlaceholderHour = 12
    /// Internal placeholder minute paired with ``enginePlaceholderHour``.
    static let enginePlaceholderMinute = 0

    /// Whether `precision` requires the honesty / confidence chrome.
    static func requiresHonesty(_ precision: BirthTimePrecisionKind) -> Bool {
        precision == .unknown
    }

    /// Parse stored profile string into a precision kind (defaults to 時辰).
    static func kind(from raw: String?) -> BirthTimePrecisionKind {
        guard let raw, let kind = BirthTimePrecisionKind(rawValue: raw) else {
            return .shichen
        }
        return kind
    }

    /// Clock used for engine / API requests — sentinel only when unknown.
    static func engineClock(
        precision: BirthTimePrecisionKind,
        exactHour: Int,
        exactMinute: Int,
        shichen: Shichen
    ) -> (hour: Int, minute: Int) {
        switch precision {
        case .exact:
            return (exactHour, exactMinute)
        case .shichen:
            return (shichen.representativeHour, 0)
        case .unknown:
            return (enginePlaceholderHour, enginePlaceholderMinute)
        }
    }

    /// UI label for the birth-time field when unknown — never noon / mid-時辰.
    static let unknownTimeLabelZh = "不詳"
    static let unknownTimeLabelEn = "Unknown"

    /// Skip 定盤 during onboarding when the user chose unknown (refine later).
    static func shouldSkipOnboardingDingpan(_ precision: BirthTimePrecisionKind) -> Bool {
        precision == .unknown
    }
}

/// Copy + climax identity helpers for the unknown-time honesty path (NS-108).
enum BirthTimeHonestyCopy {
    /// Climax / Daily honesty chip (繁中 primary).
    static let chipZh = "時辰待確認 · 今日以日主為主"
    /// English secondary chip.
    static let chipEn = "Birth time TBD · today's guidance follows Day Master"
    /// Soft refine CTA → Profile / 定盤 (NS-23).
    static let softRefineCTAZh = "稍後用定盤確認"
    static let softRefineCTAEn = "Confirm later with 定盤"
    /// Daily / chart confidence note when palace-sensitive claims are muted.
    static let confidenceNoteZh = "時辰不詳 · 紫微宮位僅供參考，今日以日主為主"
    static let confidenceNoteEn = "Birth time unknown · palace claims are tentative; Day Master leads today"

    /// Banned FOMO / fear fragments for the honesty path.
    static let bannedFragments: [String] = [
        "不確認會算錯一生",
        "算錯一生",
        "錯過緣分",
        "大凶",
        "命運已定",
        "不修就錯",
    ]

    /// Day-master-led climax identity — never a confident 「命宮主星 = X」 claim.
    static func climaxIdentityZh(dayMaster: String) -> String {
        let dm = dayMaster.trimmingCharacters(in: .whitespacesAndNewlines)
        if dm.isEmpty {
            return "日主待確認 · 時辰不詳"
        }
        return "\(dm) · 時辰待確認"
    }

    /// Whether copy is free of banned fear / FOMO fragments.
    static func isCopySafe(_ text: String) -> Bool {
        !bannedFragments.contains { text.contains($0) }
    }
}

/// Presentation model for ``BirthTimeConfidenceBanner`` (NS-108).
struct BirthTimeConfidenceBannerModel: Equatable, Sendable {
    let noteZh: String
    let noteEn: String
    let softRefineCTAZh: String?
    let softRefineCTAEn: String?

    static func forUnknown(showsRefineCTA: Bool) -> BirthTimeConfidenceBannerModel {
        BirthTimeConfidenceBannerModel(
            noteZh: BirthTimeHonestyCopy.confidenceNoteZh,
            noteEn: BirthTimeHonestyCopy.confidenceNoteEn,
            softRefineCTAZh: showsRefineCTA ? BirthTimeHonestyCopy.softRefineCTAZh : nil,
            softRefineCTAEn: showsRefineCTA ? BirthTimeHonestyCopy.softRefineCTAEn : nil
        )
    }

    /// Build from a stored profile precision string; `nil` when honesty is not needed.
    static func from(precisionRaw: String?, showsRefineCTA: Bool = true) -> BirthTimeConfidenceBannerModel? {
        let kind = BirthTimeHonestyPolicy.kind(from: precisionRaw)
        guard BirthTimeHonestyPolicy.requiresHonesty(kind) else { return nil }
        return .forUnknown(showsRefineCTA: showsRefineCTA)
    }
}
