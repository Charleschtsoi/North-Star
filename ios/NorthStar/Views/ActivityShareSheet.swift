import SwiftUI
import UIKit

/// Bridges ``UIActivityViewController`` for native share (NS-46 AC2).
struct ActivityShareSheet: UIViewControllerRepresentable {
    var items: [Any]
    var onComplete: (() -> Void)?

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        vc.completionWithItemsHandler = { _, _, _, _ in
            onComplete?()
        }
        return vc
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// Preview + share CTA for a Stories-format card on Daily (NS-46 delivery).
///
/// Composition (sentence-first / optional weather band) is owned by NS-131 via
/// ``DailyShareComposition``.
struct ShareCardPreviewButton: View {
    @ObservedObject var service: ShareCardService
    var displayName: String
    /// Preferred path — NS-131 sentence-first payload.
    var composition: DailyShareComposition.Payload?
    /// Legacy fields kept for source contracts / fallbacks when composition is nil.
    var headline: String = ""
    var bodyText: String = ""
    var identityLine: String = ""
    var accessToken: String?

    var body: some View {
        Button {
            Task {
                if let composition {
                    await service.shareDailyComposition(
                        displayName: displayName,
                        composition: composition,
                        accessToken: accessToken
                    )
                } else {
                    await service.shareDailyCard(
                        displayName: displayName,
                        headline: headline,
                        body: bodyText,
                        identityLine: identityLine,
                        accessToken: accessToken
                    )
                }
            }
        } label: {
            HStack(spacing: 10) {
                if service.isGenerating {
                    ProgressView()
                        .tint(Color.northStarGold)
                }
                Text(service.isGenerating ? "產生分享卡…" : "分享到限時動態")
                    .font(NorthStarType.body(15))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .foregroundStyle(Color.northStarParchment)
            .overlay(
                Rectangle()
                    .stroke(Color.northStarGold.opacity(0.35), lineWidth: 1)
            )
        }
        .disabled(service.isGenerating || (composition == nil && headline.isEmpty))
        .accessibilityIdentifier("shareCard.cta")
        .sheet(isPresented: $service.showShareSheet) {
            ActivityShareSheet(items: service.shareItems) {
                service.showShareSheet = false
            }
            .presentationDetents([.medium, .large])
        }
    }
}
