import XCTest
@testable import NorthStar

final class AuthSessionTests: XCTestCase {
    func testAuthSessionDecoding() throws {
        let json = """
        {
          "access_token": "jwt-token",
          "token_type": "bearer",
          "expires_in": 3600,
          "user": {
            "id": "11111111-1111-1111-1111-111111111111",
            "apple_sub": "apple-sub-xyz",
            "email": "a@b.com",
            "display_name": "北辰",
            "locale": "zh-TW",
            "is_new": true
          }
        }
        """.data(using: .utf8)!

        let session = try JSONDecoder().decode(AuthSession.self, from: json)
        XCTAssertEqual(session.accessToken, "jwt-token")
        XCTAssertEqual(session.tokenType, "bearer")
        XCTAssertEqual(session.expiresIn, 3600)
        XCTAssertEqual(session.user.appleSub, "apple-sub-xyz")
        XCTAssertEqual(session.user.displayName, "北辰")
        XCTAssertTrue(session.user.isNew)
    }

    @MainActor
    func testLogoutClearsLocalSession() {
        let defaults = UserDefaults(suiteName: "northstar.tests.auth.\(UUID().uuidString)")!
        let store = AuthSessionStore(defaults: defaults)
        let session = AuthSession(
            accessToken: "tok",
            tokenType: "bearer",
            expiresIn: 60,
            user: AuthUser(
                id: UUID().uuidString,
                appleSub: "sub",
                email: nil,
                displayName: "測試",
                locale: "zh-TW",
                isNew: false
            )
        )
        store.apply(session)
        XCTAssertTrue(store.isSignedIn)
        store.logout()
        XCTAssertFalse(store.isSignedIn)
        XCTAssertNil(store.session)
        XCTAssertNil(defaults.data(forKey: "northstar.auth.session"))
    }

    func testMockAppleResultTokenFormat() {
        let result = AppleSignInCoordinator.mockResult(sub: "abc", email: "e@x.com")
        XCTAssertEqual(result.identityToken, "mock.abc.e@x.com")
    }

    func testFirebaseStubNotConfigured() async {
        let wrapper = StubFirebaseAuthWrapper(projectId: nil)
        XCTAssertFalse(wrapper.isConfigured)
        XCTAssertEqual(wrapper.readyProviders, ["apple"])
        do {
            _ = try await wrapper.verifyIDToken("x")
            XCTFail("expected notConfigured")
        } catch let error as FirebaseAuthStubError {
            XCTAssertEqual(error, .notConfigured)
        } catch {
            XCTFail("unexpected \(error)")
        }
    }

    func testAppleSignInRequestBodyEncoding() throws {
        let body = AppleSignInRequestBody(
            identityToken: "mock.sub",
            authorizationCode: "code",
            email: "a@b.com",
            fullName: "名"
        )
        let data = try JSONEncoder().encode(body)
        let obj = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        XCTAssertEqual(obj["identity_token"] as? String, "mock.sub")
        XCTAssertEqual(obj["authorization_code"] as? String, "code")
        XCTAssertEqual(obj["full_name"] as? String, "名")
    }
}
