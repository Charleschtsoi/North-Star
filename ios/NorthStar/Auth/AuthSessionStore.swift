import Combine
import Foundation

/// Persisted JWT session after Sign in with Apple (NS-04).
struct AuthSession: Codable, Equatable, Sendable {
    var accessToken: String
    var tokenType: String
    var expiresIn: Int
    var user: AuthUser

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case tokenType = "token_type"
        case expiresIn = "expires_in"
        case user
    }
}

struct AuthUser: Codable, Equatable, Sendable, Identifiable {
    let id: String
    let appleSub: String
    let email: String?
    let displayName: String?
    let locale: String
    let isNew: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case appleSub = "apple_sub"
        case email
        case displayName = "display_name"
        case locale
        case isNew = "is_new"
    }
}

struct AppleSignInRequestBody: Encodable, Sendable {
    let identityToken: String
    let authorizationCode: String?
    let email: String?
    let fullName: String?

    enum CodingKeys: String, CodingKey {
        case identityToken = "identity_token"
        case authorizationCode = "authorization_code"
        case email
        case fullName = "full_name"
    }
}

struct LogoutResponse: Decodable, Equatable, Sendable {
    let ok: Bool
    let message: String
}

/// Keychain-backed session store — logout clears the local JWT.
@MainActor
final class AuthSessionStore: ObservableObject {
    static let shared = AuthSessionStore()

    @Published private(set) var session: AuthSession?

    private let keychainKey = "northstar.auth.session"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.session = Self.load(from: defaults, key: keychainKey)
    }

    var isSignedIn: Bool { session?.accessToken.isEmpty == false }

    var bearerToken: String? { session?.accessToken }

    func apply(_ session: AuthSession) {
        self.session = session
        if let data = try? JSONEncoder().encode(session) {
            defaults.set(data, forKey: keychainKey)
        }
    }

    /// Clears local JWT session (Sign out). Server tokens remain short-lived / stateless.
    func logout() {
        session = nil
        defaults.removeObject(forKey: keychainKey)
    }

    private static func load(from defaults: UserDefaults, key: String) -> AuthSession? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(AuthSession.self, from: data)
    }
}
