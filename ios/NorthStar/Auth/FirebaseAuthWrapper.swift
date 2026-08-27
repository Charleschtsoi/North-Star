import Foundation

/// Stretch stub — Firebase Auth façade for future Google / WeChat (NS-04).
///
/// Sign in with Apple remains the MVP path. When Firebase is provisioned, implement
/// `verifyIDToken` and map providers without rewriting Apple login call sites.
protocol FirebaseAuthWrapping: Sendable {
    var isConfigured: Bool { get }
    var readyProviders: [String] { get }
    func verifyIDToken(_ idToken: String) async throws -> FederatedIdentity
}

struct FederatedIdentity: Equatable, Sendable {
    let provider: String
    let subject: String
    let email: String?
    let displayName: String?
}

enum FirebaseAuthStubError: LocalizedError, Equatable {
    case notConfigured

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Firebase Auth 尚未設定 — 請使用 Sign in with Apple"
        }
    }
}

/// No-op wrapper kept in the binary so Google/WeChat can plug in later.
struct StubFirebaseAuthWrapper: FirebaseAuthWrapping {
    let projectId: String?

    var isConfigured: Bool { projectId?.isEmpty == false }

    var readyProviders: [String] { ["apple"] }

    func verifyIDToken(_ idToken: String) async throws -> FederatedIdentity {
        _ = idToken
        throw FirebaseAuthStubError.notConfigured
    }
}

enum FirebaseAuthFactory {
    static func make(projectId: String? = nil) -> any FirebaseAuthWrapping {
        StubFirebaseAuthWrapper(projectId: projectId)
    }
}
