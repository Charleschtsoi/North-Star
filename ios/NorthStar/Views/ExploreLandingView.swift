import SwiftUI

/// Explore first-open 「從你的盤開始」 anti-feed landing (NS-94).
///
/// One composition: brand/identity · headline · one sentence · one primary CTA.
/// Secondary dismiss → calm stub. Optional tertiary 「不繼續了」 for NS-106 resume.
/// No casino progress rings, feeds, or FOMO.
struct ExploreLandingView: View {
    let content: ExploreLandingContent
    let language: AppPreferencesStore.Language
    var reduceMotion: Bool = false
    let onPrimary: () -> Void
    let onSecondaryDismiss: (() -> Void)?
    /// NS-106 — explicit discard of mid-lesson resume (never FOMO auto-expire).
    var onDiscardResume: (() -> Void)? = nil

    @State private var appear = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(Brand.appName)
                .font(NorthStarType.display(34))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("explore.landing.brand")
                .opacity(appear ? 1 : 0)

            Text("探索")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .tracking(2)
                .padding(.top, 8)
                .accessibilityIdentifier("explore.landing.eyebrow")
                .opacity(appear ? 1 : 0)

            Text(content.identityZh)
                .font(NorthStarType.body(16))
                .foregroundStyle(Color.northStarParchment.opacity(0.8))
                .padding(.top, 18)
                .accessibilityIdentifier("explore.landing.identity")
                .accessibilityLabel(content.identityZh)
                .opacity(appear ? 1 : 0)

            Text(ExploreLandingBuilder.headline(for: content, language: language))
                .font(NorthStarType.display(30))
                .foregroundStyle(Color.northStarParchment)
                .padding(.top, 20)
                .accessibilityIdentifier("explore.landing.headline")
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : (reduceMotion ? 0 : 10))

            Text(ExploreLandingBuilder.supporting(for: content, language: language))
                .font(NorthStarType.body(16))
                .foregroundStyle(Color.northStarParchment.opacity(0.72))
                .lineSpacing(5)
                .padding(.top, 14)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("explore.landing.supporting")
                .opacity(appear ? 1 : 0)

            if language == .zhHant {
                Text(content.headlineEn)
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarParchment.opacity(0.4))
                    .padding(.top, 8)
                    .accessibilityHidden(true)
                    .opacity(appear ? 1 : 0)
            }

            Spacer(minLength: 28)

            Button(action: onPrimary) {
                Text(ExploreLandingBuilder.primaryCTA(for: content, language: language))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .accessibilityIdentifier(
                content.showsResume ? "explore.resume.primary" : "explore.landing.primary"
            )
            .accessibilityLabel(
                "\(content.primaryCTAZh), \(content.primaryCTAEn)"
            )
            .opacity(appear ? 1 : 0)

            if let secondary = ExploreLandingBuilder.secondaryCTA(for: content, language: language),
               let onSecondaryDismiss {
                Button(action: onSecondaryDismiss) {
                    Text(secondary)
                        .font(NorthStarType.body(15, weight: .medium))
                        .foregroundStyle(Color.northStarGold.opacity(0.75))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .accessibilityIdentifier(
                    content.showsResume ? "explore.resume.restart" : "explore.landing.secondary"
                )
                .accessibilityLabel(
                    "\(content.secondaryCTAZh ?? secondary), \(content.secondaryCTAEn ?? secondary)"
                )
                .opacity(appear ? 1 : 0)
                .padding(.top, 4)
            }

            if let discard = ExploreLandingBuilder.discardCTA(for: content, language: language),
               let onDiscardResume {
                Button(action: onDiscardResume) {
                    Text(discard)
                        .font(NorthStarType.caption(13))
                        .foregroundStyle(Color.northStarParchment.opacity(0.45))
                        .underline()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("explore.resume.discard")
                .opacity(appear ? 1 : 0)
            }
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(content.showsResume ? "explore.resume" : "explore.landing")
        .onAppear {
            if reduceMotion {
                appear = true
            } else {
                withAnimation(.easeOut(duration: 0.55)) { appear = true }
            }
        }
    }
}

#Preview("First run") {
    ZStack {
        InkWashBackground(accent: .northStarGold)
        ExploreLandingView(
            content: ExploreLandingBuilder.make(
                identity: DualIdentitySummary(
                    dayMaster: "壬水",
                    mingGongStars: ["紫微", "天府"],
                    summary: "壬水 · 紫微天府",
                    hasMingGongStars: true,
                    birthFingerprint: nil
                )
            ),
            language: .zhHant,
            reduceMotion: true,
            onPrimary: {},
            onSecondaryDismiss: {}
        )
        .padding(22)
    }
    .preferredColorScheme(.dark)
}
