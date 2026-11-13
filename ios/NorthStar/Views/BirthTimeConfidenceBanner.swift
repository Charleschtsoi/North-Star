import SwiftUI

/// Visible confidence note when birth-time precision is ``unknown`` (NS-108).
///
/// Used on climax, Daily, and 命盤 surfaces that would otherwise over-claim 紫微 宮位.
struct BirthTimeConfidenceBanner: View {
    let model: BirthTimeConfidenceBannerModel
    var onSoftRefine: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(model.noteZh)
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .accessibilityIdentifier("birthTime.confidence.note.zh")
                .accessibilityLabel(model.noteZh)

            Text(model.noteEn)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .accessibilityIdentifier("birthTime.confidence.note.en")
                .accessibilityHidden(true)

            if let ctaZh = model.softRefineCTAZh, let onSoftRefine {
                Button {
                    onSoftRefine()
                } label: {
                    Text(ctaZh)
                        .font(NorthStarType.body(14, weight: .medium))
                        .foregroundStyle(Color.northStarGold.opacity(0.85))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 4)
                }
                .accessibilityIdentifier("birthTime.confidence.refine")
                .accessibilityLabel(
                    "\(ctaZh), \(model.softRefineCTAEn ?? BirthTimeHonestyCopy.softRefineCTAEn)"
                )
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .stroke(Color.northStarGold.opacity(0.28), lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("birthTime.confidence.banner")
    }
}

#Preview {
    ZStack {
        InkWashBackground(accent: .northStarGold)
        BirthTimeConfidenceBanner(
            model: .forUnknown(showsRefineCTA: true),
            onSoftRefine: {}
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}
