import SwiftUI

/// Episodic long-gap re-entry sheet after ≥14 quiet days (NS-71).
///
/// Today-only: identity + warm welcome + primary CTA → Daily.
/// No catch-up bullets, no missed-day red chrome, no paywall.
/// Optional secondary opens a single last-available daily card (not an archive).
struct LongGapReentrySheet: View {
    let content: LongGapReentryContent
    let language: AppPreferencesStore.Language
    let lastCardHeadline: String?
    let lastCardBody: String?
    let onContinue: () -> Void
    let onOpenLastCard: (() -> Void)?

    @State private var showLastCard = false

    var body: some View {
        ZStack {
            InkWashBackground()
            VStack(alignment: .leading, spacing: 0) {
                Text(LongGapReentryCopy.string(LongGapReentryCopy.Keys.title, language: language))
                    .font(NorthStarType.display(28, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("longGapReentry.title")

                Text(content.identityLine)
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarGold.opacity(0.95))
                    .tracking(1.2)
                    .padding(.top, 12)
                    .accessibilityIdentifier("longGapReentry.identity")

                Text(content.welcome)
                    .font(NorthStarType.body(16))
                    .foregroundStyle(Color.northStarParchment.opacity(0.88))
                    .lineSpacing(5)
                    .padding(.top, 20)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("longGapReentry.welcome")

                Text(content.todaySummary)
                    .font(NorthStarType.display(20, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .padding(.top, 28)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("longGapReentry.todaySummary")

                Spacer(minLength: 24)

                Button(action: onContinue) {
                    Text(LongGapReentryCopy.string(LongGapReentryCopy.Keys.primaryCTA, language: language))
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .accessibilityIdentifier("longGapReentry.primaryCTA")
                .accessibilityLabel(
                    LongGapReentryCopy.string(LongGapReentryCopy.Keys.primaryCTA, language: .en)
                )

                if content.lastAvailableDayKey != nil, onOpenLastCard != nil {
                    Button {
                        showLastCard = true
                        onOpenLastCard?()
                    } label: {
                        Text(LongGapReentryCopy.string(LongGapReentryCopy.Keys.secondaryCTA, language: language))
                            .font(NorthStarType.body(14))
                            .foregroundStyle(Color.northStarParchment.opacity(0.72))
                            .frame(maxWidth: .infinity)
                            .padding(.top, 16)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("longGapReentry.secondaryCTA")
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        // Explicitly no cinnabar / red missed-day chrome on this surface.
        .accessibilityIdentifier("longGapReentry.sheet")
        .sheet(isPresented: $showLastCard) {
            lastCardSheet
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    /// Single prior card glance — never a scrollable archive feed.
    private var lastCardSheet: some View {
        ZStack {
            InkWashBackground()
            VStack(alignment: .leading, spacing: 16) {
                Text(LongGapReentryCopy.string(LongGapReentryCopy.Keys.lastCardTitle, language: language))
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.9))
                    .tracking(2)
                    .accessibilityIdentifier("longGapReentry.lastCardTitle")

                if let day = content.lastAvailableDayKey {
                    Text(day)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarParchment.opacity(0.55))
                        .accessibilityIdentifier("longGapReentry.lastCardDay")
                }

                Text(lastCardHeadline ?? content.todaySummary)
                    .font(NorthStarType.display(20, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("longGapReentry.lastCardHeadline")

                if let body = lastCardBody, !body.isEmpty {
                    Text(body)
                        .font(NorthStarType.body(14))
                        .foregroundStyle(Color.northStarParchment.opacity(0.82))
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("longGapReentry.lastCardBody")
                }

                Spacer(minLength: 12)

                Button {
                    showLastCard = false
                } label: {
                    Text(LongGapReentryCopy.string(LongGapReentryCopy.Keys.lastCardClose, language: language))
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .accessibilityIdentifier("longGapReentry.lastCardClose")
            }
            .padding(24)
        }
        .accessibilityIdentifier("longGapReentry.lastCardSheet")
    }
}
