import SwiftUI

/// Post-reveal 「兩種視角」 beat — 八字節奏 · 紫微領域 (NS-136).
///
/// Optional peeks open a one-breath chart glance sheet then return.
/// Primary continue wires to NS-92 climax / Daily handoff — never blocks Daily.
/// No OS notification, Apple Sign In, friends, or paywall on this beat.
struct OnboardingDualLensView: View {
    let content: OnboardingDualLensContent
    /// Reveal snapshot for optional peeks (pillars / 命宮 only).
    var reveal: DualChartRevealContent?
    /// Prefer Reduce Motion — copy stays readable without staged spectacle.
    var reduceMotion: Bool = false
    let onPrimaryContinue: () -> Void
    let onPeek: (OnboardingDualLensPeek) -> Void

    @State private var appear = false
    @State private var peek: OnboardingDualLensPeek?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 20)

            Text(content.eyebrowZh)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)
                .accessibilityIdentifier("onboarding.dualLens.eyebrow")
                .accessibilityLabel("\(content.eyebrowZh), \(content.eyebrowEn)")
                .opacity(appear ? 1 : 0)

            Text(content.identityZh)
                .font(NorthStarType.display(28))
                .foregroundStyle(Color.northStarParchment)
                .padding(.top, 12)
                .accessibilityIdentifier("onboarding.dualLens.identity")
                .accessibilityLabel(content.identityZh)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : (reduceMotion ? 0 : 8))

            Text(content.titleZh)
                .font(NorthStarType.body(17, weight: .semibold))
                .foregroundStyle(Color.northStarParchment.opacity(0.9))
                .padding(.top, 20)
                .accessibilityIdentifier("onboarding.dualLens.title.zh")
                .accessibilityLabel("\(content.titleZh), \(content.titleEn)")
                .opacity(appear ? 1 : 0)

            Text(content.titleEn)
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .padding(.top, 4)
                .accessibilityHidden(true)
                .opacity(appear ? 1 : 0)

            lensRow(
                jobZh: content.baziJobZh,
                jobEn: content.baziJobEn,
                identifier: "onboarding.dualLens.bazi"
            )
            .padding(.top, 28)

            lensRow(
                jobZh: content.ziweiJobZh,
                jobEn: content.ziweiJobEn,
                identifier: "onboarding.dualLens.ziwei"
            )
            .padding(.top, 16)

            Spacer(minLength: 24)

            HStack(spacing: 12) {
                Button {
                    onPeek(.bazi)
                    peek = .bazi
                } label: {
                    Text(content.peekBaziZh)
                        .font(NorthStarType.body(15, weight: .medium))
                        .foregroundStyle(Color.northStarGold.opacity(0.9))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .accessibilityIdentifier("onboarding.dualLens.peek.bazi")
                .accessibilityLabel("\(content.peekBaziZh), \(content.peekBaziEn)")

                Button {
                    onPeek(.ziwei)
                    peek = .ziwei
                } label: {
                    Text(content.peekZiweiZh)
                        .font(NorthStarType.body(15, weight: .medium))
                        .foregroundStyle(Color.northStarGold.opacity(0.9))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .accessibilityIdentifier("onboarding.dualLens.peek.ziwei")
                .accessibilityLabel("\(content.peekZiweiZh), \(content.peekZiweiEn)")
            }
            .opacity(appear ? 1 : 0)

            Button(action: onPrimaryContinue) {
                Text(content.primaryCTAZh)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .accessibilityIdentifier("onboarding.dualLens.primary")
            .accessibilityLabel("\(content.primaryCTAZh), \(content.primaryCTAEn)")
            .opacity(appear ? 1 : 0)
            .padding(.top, 12)
            .padding(.bottom, 8)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("onboarding.dualLens")
        .onAppear {
            if reduceMotion {
                appear = true
            } else {
                withAnimation(.easeOut(duration: 0.4)) { appear = true }
            }
            AnalyticsService.shared.trackOnboardingDualLensShown()
        }
        .sheet(item: $peek) { kind in
            OnboardingDualLensPeekSheet(
                kind: kind,
                reveal: reveal,
                onDismiss: { peek = nil }
            )
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
    }

    private func lensRow(jobZh: String, jobEn: String, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(jobZh)
                .font(NorthStarType.body(18, weight: .medium))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("\(identifier).zh")
                .accessibilityLabel("\(jobZh), \(jobEn)")
            Text(jobEn)
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .accessibilityHidden(true)
        }
        .opacity(appear ? 1 : 0)
    }
}

extension OnboardingDualLensPeek: Identifiable {
    var id: String { rawValue }
}

/// One-breath chart glance — pillars or 命宮 only; dismiss returns to the beat.
private struct OnboardingDualLensPeekSheet: View {
    let kind: OnboardingDualLensPeek
    let reveal: DualChartRevealContent?
    let onDismiss: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(kind == .bazi ? "八字節奏" : "紫微領域")
                        .font(NorthStarType.display(24))
                        .foregroundStyle(Color.northStarInk)
                        .accessibilityIdentifier("onboarding.dualLens.peek.title")

                    Text(kind == .bazi
                         ? "四柱是時間的節拍——年、月、日、時。"
                         : "命宮是領域的入口——人生各宮由此展開。")
                        .font(NorthStarType.body(15))
                        .foregroundStyle(Color.northStarInk.opacity(0.75))
                        .accessibilityIdentifier("onboarding.dualLens.peek.body")

                    if kind == .bazi {
                        baziGlance
                    } else {
                        ziweiGlance
                    }
                }
                .padding(24)
            }
            .background(Color.northStarParchment.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("回到雙視角", action: onDismiss)
                        .accessibilityIdentifier("onboarding.dualLens.peek.dismiss")
                }
            }
        }
    }

    @ViewBuilder
    private var baziGlance: some View {
        let pillars = reveal?.pillars ?? []
        // Glance only — at most the four pillars (never 十神 glossary).
        ForEach(pillars.prefix(4)) { pillar in
            HStack {
                Text(pillar.title)
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarGold)
                Text(pillar.label)
                    .font(NorthStarType.body(17, weight: .medium))
                    .foregroundStyle(Color.northStarInk)
            }
            .accessibilityLabel("\(pillar.title) \(pillar.label)")
        }
        if pillars.isEmpty {
            Text("四柱會在命盤裡等你。")
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarInk.opacity(0.6))
        }
    }

    @ViewBuilder
    private var ziweiGlance: some View {
        let stars = reveal?.mingGongStars ?? []
        let ming = stars.isEmpty ? "命宮" : "命宮 · \(stars.joined(separator: "、"))"
        Text(ming)
            .font(NorthStarType.body(17, weight: .medium))
            .foregroundStyle(Color.northStarInk)
            .accessibilityIdentifier("onboarding.dualLens.peek.mingGong")
        // One palace breath only — never dump full 十二宮.
        if let first = reveal?.radialPalaceOrder.first {
            Text(first.name)
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarInk.opacity(0.55))
                .accessibilityHidden(true)
        }
    }
}

#Preview {
    ZStack {
        InkWashBackground(accent: .northStarGold)
        OnboardingDualLensView(
            content: OnboardingDualLensBuilder.make(
                identitySummary: DualIdentitySummary.productSpecExample
            ),
            reveal: nil,
            reduceMotion: true,
            onPrimaryContinue: {},
            onPeek: { _ in }
        )
    }
    .preferredColorScheme(.dark)
}
