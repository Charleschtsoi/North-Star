import SwiftUI

/// Post-reveal climax — 日主·命宮 + one agency sentence + 「看今日指引」 (NS-92).
///
/// NS-108 — when birth time is unknown, honesty chip replaces confident 命宮 claims
/// and a soft 「稍後用定盤確認」 CTA deep-links to Profile (skippable, no FOMO).
///
/// No OS notification dialog, no hard paywall, no forced Add Friends on this screen.
struct OnboardingClimaxView: View {
    let content: OnboardingClimaxContent
    /// Prefer Reduce Motion for Presence without staged spectacle (NS-92 QA).
    var reduceMotion: Bool = false
    let onPrimaryDaily: () -> Void
    let onSecondarySkip: () -> Void
    /// Soft 定盤 refine → Profile (NS-108); optional when precision is known.
    var onSoftRefine: (() -> Void)? = nil

    @State private var appear = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 24)

            Text(content.showsHonesty ? "今日以日主為主" : "你的雙盤身份")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)
                .accessibilityIdentifier("onboarding.climax.eyebrow")
                .opacity(appear ? 1 : 0)

            Text(content.identityZh)
                .font(NorthStarType.display(34))
                .foregroundStyle(Color.northStarParchment)
                .padding(.top, 14)
                .accessibilityIdentifier("onboarding.climax.identity")
                .accessibilityLabel(content.identityZh)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : (reduceMotion ? 0 : 10))

            if let chipZh = content.honestyChipZh {
                Text(chipZh)
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarGold.opacity(0.92))
                    .padding(.top, 12)
                    .accessibilityIdentifier("onboarding.climax.honestyChip")
                    .accessibilityLabel(chipZh)
                    .opacity(appear ? 1 : 0)
                if let chipEn = content.honestyChipEn {
                    Text(chipEn)
                        .font(NorthStarType.caption(11))
                        .foregroundStyle(Color.northStarParchment.opacity(0.45))
                        .padding(.top, 4)
                        .accessibilityHidden(true)
                        .opacity(appear ? 1 : 0)
                }
            }

            Text(content.agencySentenceZh)
                .font(NorthStarType.body(17))
                .foregroundStyle(Color.northStarParchment.opacity(0.82))
                .lineSpacing(6)
                .padding(.top, 22)
                .accessibilityIdentifier("onboarding.climax.agency.zh")
                .opacity(appear ? 1 : 0)

            Text(content.agencySentenceEn)
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .lineSpacing(4)
                .padding(.top, 8)
                .accessibilityIdentifier("onboarding.climax.agency.en")
                .accessibilityHidden(true)
                .opacity(appear ? 1 : 0)

            Spacer(minLength: 32)

            Button(action: onPrimaryDaily) {
                Text(content.primaryCTAZh)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .accessibilityIdentifier("onboarding.climax.primary")
            .accessibilityLabel("\(content.primaryCTAZh), \(content.primaryCTAEn)")
            .opacity(appear ? 1 : 0)

            if let refineZh = content.softRefineCTAZh, let onSoftRefine {
                Button(action: onSoftRefine) {
                    Text(refineZh)
                        .font(NorthStarType.body(15, weight: .medium))
                        .foregroundStyle(Color.northStarGold.opacity(0.85))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .accessibilityIdentifier("onboarding.climax.softRefine")
                .accessibilityLabel(
                    "\(refineZh), \(content.softRefineCTAEn ?? BirthTimeHonestyCopy.softRefineCTAEn)"
                )
                .opacity(appear ? 1 : 0)
                .padding(.top, 2)
            }

            Button(action: onSecondarySkip) {
                Text(content.secondaryCTAZh)
                    .font(NorthStarType.body(15, weight: .medium))
                    .foregroundStyle(Color.northStarGold.opacity(0.75))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .accessibilityIdentifier("onboarding.climax.secondary")
            .accessibilityLabel("\(content.secondaryCTAZh), \(content.secondaryCTAEn)")
            .opacity(appear ? 1 : 0)
            .padding(.top, 4)
            .padding(.bottom, 8)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("onboarding.climax")
        .onAppear {
            // Reduce Motion still shows identity + CTA — only skips offset flourish.
            if reduceMotion {
                appear = true
            } else {
                withAnimation(.easeOut(duration: 0.45)) { appear = true }
            }
            AnalyticsService.shared.trackOnboardingWowShown(identity: content.identityZh)
        }
    }
}

#Preview {
    ZStack {
        InkWashBackground(accent: .northStarGold)
        OnboardingClimaxView(
            content: OnboardingClimaxBuilder.make(
                identitySummary: DualIdentitySummary.productSpecExample,
                dayMaster: "壬水",
                precision: .unknown
            ),
            reduceMotion: true,
            onPrimaryDaily: {},
            onSecondarySkip: {},
            onSoftRefine: {}
        )
    }
    .preferredColorScheme(.dark)
}
