import XCTest
@testable import NorthStar

final class HealthResponseTests: XCTestCase {
    func testHealthResponseDecoding() throws {
        let json = """
        {
          "status": "ok",
          "service": "NorthStar",
          "env": "dev",
          "timestamp": "2026-07-28T00:00:00+00:00",
          "version": "0.1.0"
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(HealthResponse.self, from: json)
        XCTAssertEqual(decoded.status, "ok")
        XCTAssertEqual(decoded.service, "NorthStar")
        XCTAssertEqual(decoded.env, "dev")
        XCTAssertEqual(decoded.version, "0.1.0")
    }

    func testAppEnvironmentBootstrapDefaults() {
        let env = AppEnvironment(
            stage: .dev,
            apiBaseURL: URL(string: "http://127.0.0.1:8000")!
        )
        XCTAssertEqual(env.stage, .dev)
        XCTAssertEqual(env.apiBaseURL.host, "127.0.0.1")
    }
}
