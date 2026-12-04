import SwiftUI

/// In-app pre-permission soft-ask after first 每日 value (NS-86 / NS-129).
///
/// 繁中 primary; mock lock-screen line in agency tone.
/// - `.firstAllow` → OS Allow dialog (NS-86)
/// - `.upgradeFromProvisional` → 「改為在鎖屏輕輕提醒」 (NS-129)
/// 「稍後」 leaves auth unchanged. No FOMO / streak / paywall copy.
struct NotificationSoftAskSheet: View {
    let mockTitle: String
    let mockBody: String
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    /// NS-129 — distinguishes first Allow vs provisional upgrade copy.
    var mode: NotificationPermissionGateway.SoftAskMode = .firstAllow
    let onAllow: () -> Void
    let onLater: () -> Void

    var body: some View {
        ZStack {
            InkWashBackground()
            VStack(alignment: .leading, spacing: 0) {
                Text(copy.title)
                    .font(NorthStarType.display(26, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("softAsk.title")
                    .accessibilityAddTraits(.isHeader)

                Text(copy.subtitle)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                    .accessibilityIdentifier("softAsk.subtitle")

                mockLockScreen
                    .padding(.top, 28)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(copy.mockA11yLabel)
                    .accessibilityIdentifier("softAsk.mock")

                Text(copy.promise)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 20)
                    .accessibilityIdentifier("softAsk.promise")

                Spacer(minLength: 24)

                Button(action: onAllow) {
                    Text(copy.primaryCTA)
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .accessibilityIdentifier("softAsk.primaryCTA")
                .accessibilityLabel(copy.primaryCTAA11yEn)

                Button(action: onLater) {
                    Text(copy.secondaryCTA)
                        .font(NorthStarType.body(15, weight: .medium))
                        .foregroundStyle(Color.northStarParchment.opacity(0.75))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .padding(.top, 8)
                .accessibilityIdentifier("softAsk.secondaryCTA")
                .accessibilityLabel(NotificationSoftAskCopy.secondaryCTAEn)
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        .accessibilityIdentifier("softAsk.sheet")
        // Reduce Motion: no decorative shimmer on the mock card.
        .transaction { txn in
            if reduceMotion { txn.animation = nil }
        }
    }

    private var copy: NotificationSoftAskCopy.Resolved {
        NotificationSoftAskCopy.resolve(language: language, mode: mode)
    }

    private var mockLockScreen: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.northStarGold)
                    .accessibilityHidden(true)
                Text(mockTitle)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarParchment.opacity(0.9))
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(copy.nowLabel)
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.45))
            }
            Text(mockBody)
                .font(NorthStarType.body(14))
                .foregroundStyle(Color.northStarParchment.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
                .lineLimit(3)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.northStarInk.opacity(0.55))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.northStarParchment.opacity(0.12), lineWidth: 1)
                )
        )
    }
}

/// Bilingual soft-ask copy bank (繁中 primary / EN secondary).
enum NotificationSoftAskCopy {
    static let titleZh = "晨間一句，剛好就好"
    static let titleEn = "One calm morning line"
    static let subtitleZh = "看過今日指引後，可選擇開啟「晨間指引」。每天最多一句，安靜時段不會打擾。"
    static let subtitleEn = "After today's guidance, you can turn on Morning guidance. One line a day — quiet hours stay quiet."
    /// NS-115 — soft-ask promises the morning category only; evening never required for Allow.
    static let promiseZh = NotificationCategorySoftAskPromise.morningOnlyZh
    static let promiseEn = NotificationCategorySoftAskPromise.morningOnlyEn
    static let primaryCTAZh = "開啟晨間指引"
    static let primaryCTAEn = "Enable morning guidance"
    static let secondaryCTAZh = "稍後"
    static let secondaryCTAEn = "Later"
    static let nowLabelZh = "現在"
    static let nowLabelEn = "now"
    static let mockA11yZh = "晨間提醒預覽"
    static let mockA11yEn = "Morning reminder preview"

    // NS-129 — provisional → lock-screen upgrade copy.
    static let upgradeTitleZh = "想在鎖屏輕輕提醒嗎？"
    static let upgradeTitleEn = "Prefer a gentle lock-screen nudge?"
    static let upgradeSubtitleZh = "通知中心試用過了。若願意，可改為在鎖屏輕輕提醒——仍是每天最多一句，安靜時段不會打擾。"
    static let upgradeSubtitleEn = "You've tried Notification Center quietly. If you like, switch to a gentle lock-screen reminder — still one line a day, quiet hours stay quiet."
    static let upgradePromiseZh = "改為鎖屏提醒後，仍只開「晨間指引」；晚間可另外再說。"
    static let upgradePromiseEn = "Lock-screen upgrade still enables Morning guidance only; evening stays optional."
    /// Acceptance CTA — provisional upgrade.
    static let upgradePrimaryCTAZh = "改為在鎖屏輕輕提醒"
    static let upgradePrimaryCTAEn = "Upgrade to lock-screen reminders"

    /// Default mock title when identity is unavailable.
    static let mockTitleFallbackZh = "\(Brand.appName) · 今天這一句"
    static let mockTitleFallbackEn = "\(Brand.appName) · Today's line"

    struct Resolved {
        let title: String
        let subtitle: String
        let promise: String
        let primaryCTA: String
        let secondaryCTA: String
        let nowLabel: String
        let mockA11yLabel: String
        let primaryCTAA11yEn: String
    }

    static func resolve(
        language: AppPreferencesStore.Language,
        mode: NotificationPermissionGateway.SoftAskMode = .firstAllow
    ) -> Resolved {
        let upgrade = mode == .upgradeFromProvisional
        switch language {
        case .en:
            return Resolved(
                title: upgrade ? upgradeTitleEn : titleEn,
                subtitle: upgrade ? upgradeSubtitleEn : subtitleEn,
                promise: upgrade ? upgradePromiseEn : promiseEn,
                primaryCTA: upgrade ? upgradePrimaryCTAEn : primaryCTAEn,
                secondaryCTA: secondaryCTAEn,
                nowLabel: nowLabelEn,
                mockA11yLabel: mockA11yEn,
                primaryCTAA11yEn: upgrade ? upgradePrimaryCTAEn : primaryCTAEn
            )
        case .zhHant:
            return Resolved(
                title: upgrade ? upgradeTitleZh : titleZh,
                subtitle: upgrade ? upgradeSubtitleZh : subtitleZh,
                promise: upgrade ? upgradePromiseZh : promiseZh,
                primaryCTA: upgrade ? upgradePrimaryCTAZh : primaryCTAZh,
                secondaryCTA: secondaryCTAZh,
                nowLabel: nowLabelZh,
                mockA11yLabel: mockA11yZh,
                primaryCTAA11yEn: upgrade ? upgradePrimaryCTAEn : primaryCTAEn
            )
        }
    }

    /// Build a mock lock-screen body in agency tone (no FOMO).
    static func mockBody(
        for profile: LocalUserProfile,
        cachedChart: DualChartResponse?,
        language: AppPreferencesStore.Language
    ) -> String {
        let body = DailyGuidanceLibrary.notificationBody(
            profile: profile,
            cachedChart: cachedChart,
            record: false
        )
        // Soft guard — never surface banned fragments in the mock.
        for fragment in NotificationPermissionCoordinator.bannedCopyFragments {
            if body.contains(fragment) {
                return language == .en
                    ? "A calm line for your morning — when you have a minute."
                    : "一句安靜的晨間提醒，留給你有空的時候。"
            }
        }
        return body
    }

    static func mockTitle(
        identity: String?,
        language: AppPreferencesStore.Language
    ) -> String {
        if let identity, !identity.isEmpty {
            return language == .en
                ? "\(Brand.appName) · \(identity)"
                : "\(Brand.appName) · \(identity)"
        }
        return language == .en ? mockTitleFallbackEn : mockTitleFallbackZh
    }
}
