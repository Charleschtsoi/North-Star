import SwiftUI

/// Compact 「今晚已收」 surface after evening wind-down close (NS-111).
///
/// Composition: optional identity + tonight’s dual takeaway + soft agency copy +
/// single 「再看一眼」. No streak, missed-night counters, or sleep-anxiety chrome.
struct EveningCompleteGlanceView: View {
    let identityLine: String?
    let takeaway: String
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    let onExpand: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(copy.title)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .tracking(2.0)
                .accessibilityIdentifier("eveningComplete.title")
                .accessibilityAddTraits(.isHeader)

            if let identityLine, !identityLine.isEmpty {
                Text(identityLine)
                    .font(NorthStarType.display(20, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .padding(.top, 12)
                    .accessibilityIdentifier("eveningComplete.identity")
            }

            if !takeaway.isEmpty {
                Text(takeaway)
                    .font(NorthStarType.body(16, weight: .medium))
                    .foregroundStyle(Color.northStarParchment.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, identityLine == nil || identityLine?.isEmpty == true ? 12 : 10)
                    .accessibilityIdentifier("eveningComplete.takeaway")
            }

            Text(copy.soft)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
                .accessibilityIdentifier("eveningComplete.soft")

            Button(action: onExpand) {
                Text(copy.expandCTA)
            }
            .buttonStyle(NorthStarSecondaryButtonStyle())
            .padding(.top, 18)
            .accessibilityIdentifier("eveningComplete.expandCTA")
            .accessibilityLabel(EveningCompleteCopy.expandCTAEn)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
        .accessibilityIdentifier("eveningComplete.glance")
        .transaction { txn in
            if reduceMotion { txn.animation = nil }
        }
    }

    private var copy: EveningCompleteCopy.Resolved {
        EveningCompleteCopy.resolve(language: language)
    }
}
