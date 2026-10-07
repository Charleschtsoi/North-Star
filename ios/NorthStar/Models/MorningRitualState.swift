import Foundation

/// Loading / empty / error / ready phases for the Home morning ritual CTA (NS-60).
enum MorningRitualPhase: String, Equatable, Sendable, CaseIterable {
    case loading
    case empty
    case error
    case ready
}

/// Bilingual-ready copy for the morning ritual surface (繁中 primary, EN secondary).
///
/// Invitation tone only — never guilt / FOMO framing.
struct MorningRitualCopy: Equatable, Sendable {
    let titleZh: String
    let titleEn: String
    let supportingZh: String
    let supportingEn: String
    let ctaZh: String
    let ctaEn: String

    /// Primary CTA label shown in UI (繁體中文).
    var primaryCTA: String { ctaZh }

    /// Primary title shown in UI (繁體中文).
    var primaryTitle: String { titleZh }

    /// Primary supporting line (繁體中文).
    var primarySupporting: String { supportingZh }

    static func forPhase(_ phase: MorningRitualPhase) -> MorningRitualCopy {
        switch phase {
        case .loading:
            return MorningRitualCopy(
                titleZh: "今日指引",
                titleEn: "Today's guidance",
                supportingZh: "正在備好今天的雙盤指引…",
                supportingEn: "Preparing today's dual-system guidance…",
                ctaZh: "稍候",
                ctaEn: "Please wait"
            )
        case .empty:
            return MorningRitualCopy(
                titleZh: "今日指引",
                titleEn: "Today's guidance",
                supportingZh: "完成排盤後，這裡會成為你的晨間入口。",
                supportingEn: "After your chart is set, this becomes your morning doorway.",
                ctaZh: "先去完成排盤",
                ctaEn: "Finish chart setup"
            )
        case .error:
            return MorningRitualCopy(
                titleZh: "今日指引",
                titleEn: "Today's guidance",
                supportingZh: "暫時無法同步完整命盤。離線指引仍可打開。",
                supportingEn: "Full chart sync paused. Offline guidance is still available.",
                ctaZh: "打開今日指引",
                ctaEn: "Open today's guidance"
            )
        case .ready:
            return MorningRitualCopy(
                titleZh: "今日指引",
                titleEn: "Today's guidance",
                supportingZh: "今日指引已備好。一鍵進入每日。",
                supportingEn: "Today's guidance is ready. One tap into Daily.",
                ctaZh: "打開今日指引",
                ctaEn: "Open today's guidance"
            )
        }
    }
}

/// Resolved Home morning-ritual presentation model (NS-60).
///
/// Deep-links into NS-32 Daily (`AppTab.daily`) when the user can open guidance.
struct MorningRitualModel: Equatable, Sendable {
    let phase: MorningRitualPhase
    /// 「日主 · 命宮主星」 chip near the CTA when available.
    let identityChip: String?
    let copy: MorningRitualCopy
    /// When true, tapping navigates to Daily fortune content.
    let canOpenDaily: Bool

    /// Analytics event name for the CTA tap (ties to NS-50).
    static let analyticsEventName = "morning_ritual_tap"

    /// Deep-link target for the ritual CTA (NS-32 Daily tab).
    static let dailyDeepLink = AppTab.daily.deepLinkURL

    /// Resolve calm Home CTA state from profile / chart sync signals.
    static func resolve(
        hasProfile: Bool,
        isGeneratingChart: Bool,
        chartError: String?,
        identity: DualIdentitySummary?,
        hasBirthData: Bool
    ) -> MorningRitualModel {
        let chip = identity?.summary

        if !hasProfile || !hasBirthData {
            let phase: MorningRitualPhase = .empty
            return MorningRitualModel(
                phase: phase,
                identityChip: chip,
                copy: .forPhase(phase),
                canOpenDaily: false
            )
        }

        if isGeneratingChart && identity == nil {
            let phase: MorningRitualPhase = .loading
            return MorningRitualModel(
                phase: phase,
                identityChip: nil,
                copy: .forPhase(phase),
                canOpenDaily: false
            )
        }

        if let chartError, !chartError.isEmpty, identity == nil {
            // Calm error: still allow opening offline Daily when birth data exists.
            let phase: MorningRitualPhase = .error
            return MorningRitualModel(
                phase: phase,
                identityChip: chip,
                copy: .forPhase(phase),
                canOpenDaily: true
            )
        }

        let phase: MorningRitualPhase = .ready
        return MorningRitualModel(
            phase: phase,
            identityChip: chip,
            copy: .forPhase(phase),
            canOpenDaily: true
        )
    }
}
