import Foundation
import UIKit
import Combine

/// Builds share-card requests and presents native share sheets (NS-46).
///
/// Server generates the dark PNG (S3); the client opens ``UIActivityViewController``
/// with the image. PII beyond the chosen display name is stripped before upload.
@MainActor
final class ShareCardService: ObservableObject {
    @Published private(set) var isGenerating = false
    @Published private(set) var lastCard: ShareCardResponseDTO?
    @Published private(set) var errorMessage: String?
    @Published var showShareSheet = false
    @Published private(set) var shareItems: [Any] = []

    private let apiClient: APIClient

    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }

    /// Sanitize display name — empty is OK; reject email-like strings.
    nonisolated static func sanitizeDisplayName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains("@") { return "" }
        return String(trimmed.prefix(24))
    }

    /// Ensure request body never carries birth/contact PII keys.
    nonisolated static func assertNoPII(in body: ShareCardRequestBody) -> Bool {
        let blob = "\(body.displayName) \(body.headline) \(body.body) \(body.identityLine)"
        if blob.contains("@") { return false }
        for key in ShareCardLayout.bannedPIIKeys {
            if blob.localizedCaseInsensitiveContains(key) { return false }
        }
        return true
    }

    /// Generate via API then open the system share sheet with the PNG.
    func shareDailyCard(
        displayName: String,
        headline: String,
        body: String,
        identityLine: String,
        accessToken: String?
    ) async {
        errorMessage = nil
        let safeName = Self.sanitizeDisplayName(displayName)
        let request = ShareCardRequestBody(
            displayName: safeName,
            headline: String(headline.prefix(80)),
            body: String(body.prefix(160)),
            identityLine: String(identityLine.prefix(40)),
            cardKind: "daily"
        )
        guard Self.assertNoPII(in: request) else {
            errorMessage = "分享內容不能包含個人聯絡或出生資料。"
            return
        }

        isGenerating = true
        defer { isGenerating = false }

        do {
            // Prefer server-rendered S3 card when authenticated; else local fallback.
            if let token = accessToken, !token.isEmpty {
                let card = try await apiClient.createShareCard(request, accessToken: token)
                lastCard = card
                let image = try await downloadImage(from: card.imageUrl)
                shareItems = [image]
            } else {
                let image = renderLocalFallback(request: request)
                shareItems = [image]
            }
            showShareSheet = true
        } catch {
            // Offline / API failure — still allow native share of local composition.
            let image = renderLocalFallback(request: request)
            shareItems = [image]
            showShareSheet = true
            errorMessage = nil
        }
    }

    private func downloadImage(from urlString: String) async throws -> UIImage {
        guard let url = URL(string: urlString) else {
            throw APIClientError.invalidURL
        }
        if url.scheme == "memory" {
            // Tests / memory backend — render local.
            throw APIClientError.transport("memory backend")
        }
        let (data, response) = try await URLSession.shared.data(from: url)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw APIClientError.badStatus(http.statusCode, nil)
        }
        guard let image = UIImage(data: data) else {
            throw APIClientError.decoding
        }
        return image
    }

    /// Local dark 9:16 card when S3 is unreachable (still Stories-friendly).
    /// Main-actor: UIKit drawing is isolated on the iOS 26 SDK.
    func renderLocalFallback(request: ShareCardRequestBody) -> UIImage {
        let size = CGSize(
            width: ShareCardLayout.pixelWidth,
            height: ShareCardLayout.pixelHeight
        )
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            UIColor(red: 26 / 255, green: 26 / 255, blue: 26 / 255, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            let parchment = UIColor(red: 245 / 255, green: 240 / 255, blue: 232 / 255, alpha: 1)
            let gold = UIColor(red: 212 / 255, green: 175 / 255, blue: 55 / 255, alpha: 1)

            let brand = NSAttributedString(
                string: Brand.appName,
                attributes: [
                    .font: UIFont.systemFont(ofSize: 72, weight: .medium),
                    .foregroundColor: parchment,
                ]
            )
            brand.draw(at: CGPoint(x: 112, y: 140))

            if !request.displayName.isEmpty {
                let name = NSAttributedString(
                    string: request.displayName,
                    attributes: [
                        .font: UIFont.systemFont(ofSize: 36, weight: .regular),
                        .foregroundColor: gold,
                    ]
                )
                name.draw(at: CGPoint(x: 112, y: 280))
            }

            let headline = NSAttributedString(
                string: request.headline,
                attributes: [
                    .font: UIFont.systemFont(ofSize: 64, weight: .semibold),
                    .foregroundColor: parchment,
                ]
            )
            let headlineRect = CGRect(x: 112, y: 400, width: size.width - 224, height: 400)
            headline.draw(in: headlineRect)

            let body = NSAttributedString(
                string: request.body,
                attributes: [
                    .font: UIFont.systemFont(ofSize: 36, weight: .regular),
                    .foregroundColor: parchment.withAlphaComponent(0.9),
                ]
            )
            body.draw(in: CGRect(x: 112, y: 820, width: size.width - 224, height: 500))
        }
    }
}
