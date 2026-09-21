import XCTest
@testable import NorthStar

/// NS-51 — Store listing / privacy compliance wiring (wellness framing).
final class StoreComplianceTests: XCTestCase {

    func testPrivacyPolicyURLCanonical() {
        XCTAssertEqual(
            Brand.privacyPolicyURL.absoluteString,
            "https://northstar.app/privacy"
        )
    }

    func testPrivacyPromiseNeverSoldOrSharedForMarketing() {
        let promise = Brand.privacyPromiseZh
        XCTAssertTrue(promise.contains("只用於"))
        XCTAssertTrue(promise.contains("不會出售"))
        XCTAssertTrue(promise.contains("第三方") || promise.contains("行銷"))
        XCTAssertFalse(promise.contains("算命"))
    }

    func testWellnessFooterAvoidsFortuneTellingFraming() {
        XCTAssertTrue(Brand.wellnessFooterZh.contains("非占卜服務"))
        XCTAssertFalse(Brand.wellnessFooterZh.contains("算命"))
        XCTAssertEqual(Brand.privacyPolicyLinkZh, "隱私權政策")
    }

    func testAppDisplayNameIsBeichen() {
        XCTAssertEqual(Brand.appName, "北辰")
    }
}
