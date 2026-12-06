import Foundation
import UIKit
import Combine

/// Builds share-card requests and presents native share sheets (NS-46).
///
/// Server generates the dark PNG (S3); the client opens ``UIActivityViewController``
/// with the image. PII beyond the chosen display name is stripped before upload.
/// NS-131 owns the **composition** (sentence-first; meters/忌 off by default).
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
    ///
    /// Prefer ``shareDailyComposition`` (NS-131). This overload remains for
    /// callers that already hold headline/body strings.
    func shareDailyCard(
        displayName: String,
        headline: String,
        body: String,
        identityLine: String,
        accessToken: String?
    ) async {
        let composition = DailyShareComposition.Payload(
            identityLine: identityLine.isEmpty ? nil : identityLine,
            sentence: headline,
            weatherLabel: body.isEmpty ? nil : body,
            includeWeatherBand: !body.isEmpty
        )
        await shareDailyComposition(
            displayName: displayName,
            composition: composition,
            accessToken: accessToken
        )
    }

    /// NS-131 — share a sentence-first Stories composition (meters off by default).
    func shareDailyComposition(
        displayName: String,
        composition: DailyShareComposition.Payload,
        accessToken: String?
    ) async {
        errorMessage = nil
        let request = DailyShareComposition.shareCardRequest(
            displayName: displayName,
            payload: composition
        )
        guard Self.assertNoPII(in: request) else {
            errorMessage = "分享內容不能包含個人聯絡或出生資料。"
            return
        }
        guard !DailyShareComposition.containsBannedFragment(
            DailyShareComposition.rasterizedTextBlob(
                from: composition,
                displayName: request.displayName
            )
        ) else {
            errorMessage = "分享內容不符合北辰的溫柔分享約定。"
            return
        }

        isGenerating = true
        defer { isGenerating = false }

        // Analytics — render always; meter opt-in only when weather band present.
        AnalyticsService.shared.trackDailyStoriesShareRender(
            hasIdentity: composition.identityLine != nil,
            hasWeatherBand: composition.hasWeatherBand
        )
        if composition.hasWeatherBand {
            AnalyticsService.shared.trackDailyStoriesShareMeterOptIn()
        }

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
    ///
    /// Sentence-first (NS-131): identity + headline; optional weather band in
    /// ``body`` only — never meters, 忌 columns, or blur teasers.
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
            let cinnabar = UIColor(red: 196 / 255, green: 30 / 255, blue: 58 / 255, alpha: 1)

            var y: CGFloat = 140

            let brand = NSAttributedString(
                string: Brand.appName,
                attributes: [
                    .font: UIFont.systemFont(ofSize: 72, weight: .medium),
                    .foregroundColor: parchment,
                ]
            )
            brand.draw(at: CGPoint(x: 112, y: y))
            y += 100

            let kind = NSAttributedString(
                string: "今日指引",
                attributes: [
                    .font: UIFont.systemFont(ofSize: 36, weight: .regular),
                    .foregroundColor: gold,
                ]
            )
            kind.draw(at: CGPoint(x: 112, y: y))
            y += 80

            if !request.displayName.isEmpty {
                let name = NSAttributedString(
                    string: request.displayName,
                    attributes: [
                        .font: UIFont.systemFont(ofSize: 36, weight: .regular),
                        .foregroundColor: gold,
                    ]
                )
                name.draw(at: CGPoint(x: 112, y: y))
                y += 60
            }

            if !request.identityLine.isEmpty {
                let identity = NSAttributedString(
                    string: request.identityLine,
                    attributes: [
                        .font: UIFont.systemFont(ofSize: 36, weight: .regular),
                        .foregroundColor: cinnabar,
                    ]
                )
                identity.draw(at: CGPoint(x: 112, y: y))
                y += 80
            }

            let headline = NSAttributedString(
                string: request.headline,
                attributes: [
                    .font: UIFont.systemFont(ofSize: 64, weight: .semibold),
                    .foregroundColor: parchment,
                ]
            )
            let headlineRect = CGRect(x: 112, y: y, width: size.width - 224, height: 400)
            headline.draw(in: headlineRect)
            y += 420

            // Optional ≤1 weather agency band (NS-131 toggle) — never meter bars.
            if !request.body.isEmpty {
                let weather = NSAttributedString(
                    string: request.body,
                    attributes: [
                        .font: UIFont.systemFont(ofSize: 36, weight: .regular),
                        .foregroundColor: gold.withAlphaComponent(0.9),
                    ]
                )
                weather.draw(in: CGRect(x: 112, y: y, width: size.width - 224, height: 120))
            }

            let footer = NSAttributedString(
                string: "生活觀察 · 非占卜",
                attributes: [
                    .font: UIFont.systemFont(ofSize: 28, weight: .regular),
                    .foregroundColor: gold,
                ]
            )
            footer.draw(at: CGPoint(x: 112, y: size.height - 160))
        }
    }
}
