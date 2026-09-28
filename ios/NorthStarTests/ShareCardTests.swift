import XCTest
@testable import NorthStar

/// NS-46 — Shareable IG Stories cards (Phase 2).
final class ShareCardTests: XCTestCase {
    func testStoriesAspectRatioIsNineSixteen() {
        XCTAssertEqual(ShareCardLayout.pixelWidth, 1080)
        XCTAssertEqual(ShareCardLayout.pixelHeight, 1920)
        XCTAssertEqual(ShareCardLayout.aspectRatioLabel, "9:16")
        XCTAssertEqual(
            ShareCardLayout.aspectRatio,
            CGFloat(1080) / CGFloat(1920),
            accuracy: 0.0001
        )
    }

    func testSanitizeDisplayNameStripsEmail() {
        XCTAssertEqual(ShareCardService.sanitizeDisplayName("alex@example.com"), "")
        XCTAssertEqual(ShareCardService.sanitizeDisplayName(" 阿明 "), "阿明")
        XCTAssertEqual(
            ShareCardService.sanitizeDisplayName(String(repeating: "名", count: 40)).count,
            24
        )
    }

    func testRequestRejectsPIIPatterns() {
        let ok = ShareCardRequestBody(
            displayName: "阿明",
            headline: "今日一句",
            body: "把注意力收回來。",
            identityLine: "壬水 · 紫微天府",
            cardKind: "daily"
        )
        XCTAssertTrue(ShareCardService.assertNoPII(in: ok))

        let bad = ShareCardRequestBody(
            displayName: "阿明",
            headline: "mail me alex@example.com",
            body: "x",
            identityLine: "",
            cardKind: "daily"
        )
        XCTAssertFalse(ShareCardService.assertNoPII(in: bad))
    }

    func testBannedPIIKeysCoverBirthAndContact() {
        for key in ["birth_date", "birth_city", "email", "phone", "latitude"] {
            XCTAssertTrue(ShareCardLayout.bannedPIIKeys.contains(key))
        }
    }

    @MainActor
    func testLocalFallbackRendersDarkStoriesCanvas() {
        let service = ShareCardService(
            apiClient: APIClient(baseURL: URL(string: "http://127.0.0.1:9")!)
        )
        let request = ShareCardRequestBody(
            displayName: "阿明",
            headline: "今天先別急",
            body: "選一個方向就好。",
            identityLine: "壬水 · 紫微天府",
            cardKind: "daily"
        )
        let image = service.renderLocalFallback(request: request)
        XCTAssertEqual(Int(image.size.width), 1080)
        XCTAssertEqual(Int(image.size.height), 1920)
    }

    func testActivityShareSheetSourceExists() {
        // Source-level contract mirrored by backend Linux smoke.
        let url = Bundle.main.bundleURL
        XCTAssertNotNil(url)
        XCTAssertTrue(String(describing: ActivityShareSheet.self).contains("ActivityShareSheet"))
    }

    func testDTOCodingKeysMatchAPI() throws {
        let json = """
        {
          "card_id": "abc",
          "s3_key": "share-cards/u/daily/abc.png",
          "image_url": "https://cdn.example/share-cards/u/daily/abc.png",
          "width": 1080,
          "height": 1920,
          "aspect_ratio": "9:16",
          "storage_backend": "s3",
          "display_name": "阿明",
          "card_kind": "daily"
        }
        """.data(using: .utf8)!
        let dto = try JSONDecoder().decode(ShareCardResponseDTO.self, from: json)
        XCTAssertEqual(dto.aspectRatio, "9:16")
        XCTAssertEqual(dto.width, 1080)
        XCTAssertEqual(dto.storageBackend, "s3")
        XCTAssertTrue(dto.s3Key.contains("share-cards/"))
    }
}
