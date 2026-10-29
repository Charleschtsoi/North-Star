import SwiftUI

/// Optional Add Friends teaser — dismissible, invitational copy (NS-93).
///
/// Never requests contacts or OS notification authorization. Primary CTA is skip
/// (「有空再邀請」); invite start is quieter and stays opt-in (align NS-90).
struct OnboardingFriendsTeaserSheet: View {
    var content: OnboardingFriendsTeaserContent = OnboardingFriendsTeaserBuilder.make()
    var reduceMotion: Bool = false
    let onSkip: () -> Void
    let onStart: () -> Void

    @State private var appear = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(Color.northStarParchment.opacity(0.25))
                .frame(width: 36, height: 4)
                .frame(maxWidth: .infinity)
                .padding(.top, 12)
                .padding(.bottom, 20)
                .accessibilityHidden(true)

            Text(content.titleZh)
                .font(NorthStarType.display(28))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("onboarding.friends.title")
                .opacity(appear ? 1 : 0)

            Text(content.bodyZh)
                .font(NorthStarType.body(16))
                .foregroundStyle(Color.northStarParchment.opacity(0.78))
                .lineSpacing(5)
                .padding(.top, 14)
                .accessibilityIdentifier("onboarding.friends.body")
                .opacity(appear ? 1 : 0)

            Text(content.bodyEn)
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarParchment.opacity(0.42))
                .lineSpacing(3)
                .padding(.top, 8)
                .accessibilityHidden(true)
                .opacity(appear ? 1 : 0)

            Spacer(minLength: 28)

            Button(action: onSkip) {
                Text(content.skipCTAZh)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .accessibilityIdentifier("onboarding.friends.skip")
            .accessibilityLabel("\(content.skipCTAZh), \(content.skipCTAEn)")
            .opacity(appear ? 1 : 0)

            Button(action: onStart) {
                Text(content.startCTAZh)
                    .font(NorthStarType.body(15, weight: .medium))
                    .foregroundStyle(Color.northStarGold.opacity(0.8))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .accessibilityIdentifier("onboarding.friends.start")
            .accessibilityLabel("\(content.startCTAZh), \(content.startCTAEn)")
            .opacity(appear ? 1 : 0)
            .padding(.bottom, 8)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(InkWashBackground(accent: .northStarGold).ignoresSafeArea())
        .preferredColorScheme(.dark)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("onboarding.friends.teaser")
        .onAppear {
            if reduceMotion {
                appear = true
            } else {
                withAnimation(.easeOut(duration: 0.35)) { appear = true }
            }
        }
    }
}

#Preview {
    OnboardingFriendsTeaserSheet(reduceMotion: true, onSkip: {}, onStart: {})
}
