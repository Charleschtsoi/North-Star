import SwiftUI

/// Soft placeholder for Phase 1 tabs not yet fully built (合盤 / 探索).
struct PlaceholderTabView: View {
    let title: String
    let eyebrow: String
    let bodyText: String

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground(accent: .northStarGold)
                VStack(alignment: .leading, spacing: 18) {
                    Text(Brand.appName)
                        .font(NorthStarType.display(28))
                        .foregroundStyle(Color.northStarParchment)
                    Text(eyebrow)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold)
                        .tracking(2)
                    Text(title)
                        .font(NorthStarType.display(34))
                        .foregroundStyle(Color.northStarParchment)
                    Text(bodyText)
                        .font(NorthStarType.body(16))
                        .foregroundStyle(Color.northStarParchment.opacity(0.75))
                        .lineSpacing(5)
                    Spacer()
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationBarHidden(true)
        }
    }
}
