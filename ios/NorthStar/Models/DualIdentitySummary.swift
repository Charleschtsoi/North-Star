import Foundation

/// 雙盤 identity — 日主 + 命宮主星 one-liner (NS-26 / Product Spec §3.3).
///
/// Format matches backend `engine/dual.py`: 「{日主} · {命宮主星joined}」
/// e.g. 「壬水 · 紫微天府」.
struct DualIdentitySummary: Equatable, Sendable {
    /// 日主 label, e.g. `壬水` / `庚金`.
    let dayMaster: String
    /// 命宮主星 names in Traditional Chinese (order preserved).
    let mingGongStars: [String]
    /// Combined display string: 「{日主} · {命宮主星}」.
    let summary: String
    /// `true` when 命宮主星 came from a dual chart (not offline placeholder).
    let hasMingGongStars: Bool
    /// Birth fingerprint used to detect stale identity after profile edits.
    let birthFingerprint: String?

    /// Join 命宮主星 the same way as `engine/dual.py` (`"".join(ming_stars)`).
    static func mingLabel(from stars: [String]) -> String {
        let cleaned = stars.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return cleaned.isEmpty ? "命宮" : cleaned.joined()
    }

    /// Build 「{日主} · {命宮主星}」 from parts.
    static func format(dayMaster: String, mingGongStars: [String]) -> String {
        let dm = dayMaster.trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(dm) · \(mingLabel(from: mingGongStars))"
    }

    /// Stable fingerprint of birth fields that affect 排盤.
    static func birthFingerprint(for profile: LocalUserProfile) -> String {
        [
            profile.calendarKind,
            String(profile.birthYear),
            String(profile.birthMonth),
            String(profile.birthDay),
            String(profile.birthHour),
            String(profile.birthMinute),
            profile.isLeapMonth ? "1" : "0",
            profile.gender,
            String(format: "%.5f", profile.latitude),
            String(format: "%.5f", profile.longitude),
            profile.timezoneName,
        ].joined(separator: "|")
    }

    /// Prefer dual-chart identity; fall back to offline 日主 with 命宮 placeholder.
    ///
    /// NS-108 — when `birthTimePrecision` is ``unknown``, never present a confident
    /// 「命宮主星」 claim; return day-master-led summary only.
    static func resolve(
        chart: DualChartResponse?,
        natal: NatalBaZi?,
        profile: LocalUserProfile?
    ) -> DualIdentitySummary? {
        let fingerprint = profile.map { birthFingerprint(for: $0) }
        let unknownTime = profile.map {
            BirthTimeHonestyPolicy.requiresHonesty(BirthTimeHonestyPolicy.kind(from: $0.birthTimePrecision))
        } ?? false

        if let chart {
            let stars = chart.identity.mingGongStars
            let dayMaster = chart.identity.dayMaster.isEmpty
                ? (natal?.dayMasterLabelZh ?? "")
                : chart.identity.dayMaster
            guard !dayMaster.isEmpty else { return nil }
            if unknownTime {
                return DualIdentitySummary(
                    dayMaster: dayMaster,
                    mingGongStars: [],
                    summary: BirthTimeHonestyCopy.climaxIdentityZh(dayMaster: dayMaster),
                    hasMingGongStars: false,
                    birthFingerprint: fingerprint
                )
            }
            let summary = chart.identity.summary.isEmpty
                ? format(dayMaster: dayMaster, mingGongStars: stars)
                : chart.identity.summary
            return DualIdentitySummary(
                dayMaster: dayMaster,
                mingGongStars: stars,
                summary: summary,
                hasMingGongStars: !stars.isEmpty,
                birthFingerprint: fingerprint
            )
        }
        guard let natal else { return nil }
        if unknownTime {
            return DualIdentitySummary(
                dayMaster: natal.dayMasterLabelZh,
                mingGongStars: [],
                summary: BirthTimeHonestyCopy.climaxIdentityZh(dayMaster: natal.dayMasterLabelZh),
                hasMingGongStars: false,
                birthFingerprint: fingerprint
            )
        }
        return DualIdentitySummary(
            dayMaster: natal.dayMasterLabelZh,
            mingGongStars: [],
            summary: format(dayMaster: natal.dayMasterLabelZh, mingGongStars: []),
            hasMingGongStars: false,
            birthFingerprint: fingerprint
        )
    }

    /// Spec example shape: 「壬水 · 紫微天府」.
    static let productSpecExample = format(
        dayMaster: "壬水",
        mingGongStars: ["紫微", "天府"]
    )
}
