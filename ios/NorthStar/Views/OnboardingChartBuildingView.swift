import SwiftUI

/// Dedicated 「排盤中」 anticipation wait between birth confirm and NS-24 reveal (NS-150).
///
/// Calm 水墨 motion + staged copy. Exit is owned by the host after engines are ready —
/// this view never dismisses on a fixed timer. No OS permission, Apple Sign In, friends,
/// or paywall on this surface.
struct OnboardingChartBuildingView: View {
    @ObservedObject var controller: OnboardingChartBuildingController
    var reduceMotion: Bool
    var language: AppPreferencesStore.Language
    var onRetry: () -> Void

    @State private var appear = false
    @State private var announcedBeat = -1

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            VStack(spacing: 28) {
                Spacer(minLength: 48)
                spinner
                copyBlock
                if case .failed = controller.phase {
                    failureBlock
                }
                Spacer()
            }
            .padding(.horizontal, 28)
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : (reduceMotion ? 0 : 10))
        }
        .preferredColorScheme(.dark)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("onboarding.chartBuilding.root")
        .onAppear {
            withAnimation(.easeOut(duration: reduceMotion ? 0.01 : 0.45)) {
                appear = true
            }
            announceBeatIfNeeded()
        }
        .onChange(of: controller.beatIndex) { _, _ in
            announceBeatIfNeeded()
        }
        .onChange(of: controller.phase) { _, _ in
            announceBeatIfNeeded()
        }
    }

    @ViewBuilder
    private var spinner: some View {
        if reduceMotion {
            TaijiDisk()
                .fill(Color.northStarParchment.opacity(0.9))
                .overlay(
                    TaijiDisk()
                        .stroke(Color.northStarGold.opacity(0.45), lineWidth: 1)
                )
                .frame(width: 56, height: 56)
                .accessibilityLabel(titleText)
                .accessibilityIdentifier("onboarding.chartBuilding.staticTaiji")
        } else {
            TaijiSpinnerView(size: 56)
                .accessibilityIdentifier("onboarding.chartBuilding.taiji")
        }
    }

    private var copyBlock: some View {
        VStack(spacing: 14) {
            Text(eyebrowText)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)
                .accessibilityIdentifier("onboarding.chartBuilding.eyebrow")

            Text(titleText)
                .font(NorthStarType.display(32))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("onboarding.chartBuilding.title")

            Text(stageLine)
                .font(NorthStarType.body(17))
                .foregroundStyle(Color.northStarParchment.opacity(0.82))
                .multilineTextAlignment(.center)
                .lineSpacing(5)
                .accessibilityIdentifier("onboarding.chartBuilding.stage")
                .accessibilityLabel(stageLine)

            if let city = cityLine {
                Text(city)
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    .accessibilityIdentifier("onboarding.chartBuilding.city")
            }

            if controller.showsAmbientHint {
                Text(ambientText)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                    .padding(.top, 4)
                    .accessibilityIdentifier("onboarding.chartBuilding.ambient")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var failureBlock: some View {
        VStack(spacing: 16) {
            Text(failureHint)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("onboarding.chartBuilding.failureHint")

            Button(action: onRetry) {
                Text(retryLabel)
                    .frame(minWidth: 132)
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .accessibilityIdentifier("onboarding.chartBuilding.retry")
            .accessibilityLabel(retryLabel)
        }
        .padding(.top, 8)
    }

    // MARK: - Copy resolution

    private var prefersZh: Bool {
        language != .en
    }

    private var titleText: String {
        prefersZh ? OnboardingChartBuilding.titleZh : OnboardingChartBuilding.titleEn
    }

    private var eyebrowText: String {
        prefersZh ? OnboardingChartBuilding.eyebrowZh : OnboardingChartBuilding.eyebrowEn
    }

    private var stageLine: String {
        if case .ambient = controller.phase {
            return prefersZh
                ? OnboardingChartBuilding.beats.last!.zh
                : OnboardingChartBuilding.beats.last!.en
        }
        let beat = controller.currentBeat
        return prefersZh ? beat.zh : beat.en
    }

    private var ambientText: String {
        prefersZh ? OnboardingChartBuilding.ambientZh : OnboardingChartBuilding.ambientEn
    }

    private var cityLine: String? {
        prefersZh
            ? OnboardingChartBuilding.cityLineZh(cityNameZh: controller.cityNameZh)
            : OnboardingChartBuilding.cityLineEn(cityNameZh: controller.cityNameZh)
    }

    private var failureHint: String {
        prefersZh ? OnboardingChartBuilding.failureHintZh : OnboardingChartBuilding.failureHintEn
    }

    private var retryLabel: String {
        prefersZh ? OnboardingChartBuilding.retryZh : OnboardingChartBuilding.retryEn
    }

    /// VoiceOver announces stage changes without spam (once per beat / ambient / fail).
    private func announceBeatIfNeeded() {
        let token: Int
        switch controller.phase {
        case .building(let beat):
            token = beat
        case .ambient:
            token = 100
        case .failed:
            token = 200
        case .ready:
            token = 300
        case .idle:
            token = -1
        }
        guard token != announcedBeat else { return }
        announcedBeat = token
        #if canImport(UIKit)
        if token >= 0 {
            UIAccessibility.post(notification: .announcement, argument: stageAnnouncement)
        }
        #endif
    }

    private var stageAnnouncement: String {
        switch controller.phase {
        case .failed:
            return failureHint
        case .ambient:
            return "\(titleText)。\(ambientText)"
        default:
            return "\(titleText)。\(stageLine)"
        }
    }
}
