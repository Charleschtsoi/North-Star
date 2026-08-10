import SwiftUI

/// Soft placeholder for Phase 1 tabs not yet fully built (合盤 / 探索).
struct PlaceholderTabView: View {
    let title: String
    let eyebrow: String
    let bodyText: String

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground(accent: .beichenGold)
                VStack(alignment: .leading, spacing: 18) {
                    Text(Brand.appName)
                        .font(BeiChenType.display(28))
                        .foregroundStyle(Color.beichenParchment)
                    Text(eyebrow)
                        .font(BeiChenType.caption(12))
                        .foregroundStyle(Color.beichenGold)
                        .tracking(2)
                    Text(title)
                        .font(BeiChenType.display(34))
                        .foregroundStyle(Color.beichenParchment)
                    Text(bodyText)
                        .font(BeiChenType.body(16))
                        .foregroundStyle(Color.beichenParchment.opacity(0.75))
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
