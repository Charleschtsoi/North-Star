import AuthenticationServices
import Combine
import Foundation

enum AppleSignInError: LocalizedError, Equatable {
    case cancelled
    case missingIdentityToken
    case invalidTokenEncoding
    case underlying(String)

    var errorDescription: String? {
        switch self {
        case .cancelled:
            return "已取消 Apple 登入"
        case .missingIdentityToken:
            return "缺少 Apple identity token"
        case .invalidTokenEncoding:
            return "無法解碼 Apple token"
        case .underlying(let message):
            return message
        }
    }
}

struct AppleSignInResult: Equatable, Sendable {
    let identityToken: String
    let authorizationCode: String?
    let email: String?
    let fullName: String?
}

/// Coordinates Sign in with Apple via AuthenticationServices (NS-04).
@MainActor
final class AppleSignInCoordinator: NSObject, ObservableObject {
    @Published private(set) var isSigningIn = false
    @Published var lastError: String?

    private var continuation: CheckedContinuation<AppleSignInResult, Error>?

    func signIn() async throws -> AppleSignInResult {
        isSigningIn = true
        lastError = nil
        defer { isSigningIn = false }
        do {
            let result = try await withCheckedThrowingContinuation { (cont: CheckedContinuation<AppleSignInResult, Error>) in
                self.continuation = cont
                let provider = ASAuthorizationAppleIDProvider()
                let request = provider.createRequest()
                request.requestedScopes = [.fullName, .email]
                let controller = ASAuthorizationController(authorizationRequests: [request])
                controller.delegate = self
                controller.performRequests()
            }
            return result
        } catch {
            lastError = error.localizedDescription
            throw error
        }
    }

    /// Simulator / unit-test helper that mirrors backend ``APPLE_AUTH_MODE=mock``.
    static func mockResult(
        sub: String = "simulator-apple-sub",
        email: String? = "simulator@privaterelay.appleid.com",
        fullName: String? = "北辰測試"
    ) -> AppleSignInResult {
        var token = "mock.\(sub)"
        if let email, !email.isEmpty {
            token += ".\(email)"
        }
        return AppleSignInResult(
            identityToken: token,
            authorizationCode: nil,
            email: email,
            fullName: fullName
        )
    }
}

extension AppleSignInCoordinator: ASAuthorizationControllerDelegate {
    nonisolated func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithAuthorization authorization: ASAuthorization
    ) {
        Task { @MainActor in
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
                continuation?.resume(throwing: AppleSignInError.missingIdentityToken)
                continuation = nil
                return
            }
            guard let tokenData = credential.identityToken,
                  let identityToken = String(data: tokenData, encoding: .utf8)
            else {
                continuation?.resume(throwing: AppleSignInError.missingIdentityToken)
                continuation = nil
                return
            }
            let code: String?
            if let codeData = credential.authorizationCode {
                code = String(data: codeData, encoding: .utf8)
            } else {
                code = nil
            }
            var fullName: String?
            if let name = credential.fullName {
                let formatted = PersonNameComponentsFormatter().string(from: name)
                if !formatted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    fullName = formatted
                }
            }
            let result = AppleSignInResult(
                identityToken: identityToken,
                authorizationCode: code,
                email: credential.email,
                fullName: fullName
            )
            continuation?.resume(returning: result)
            continuation = nil
        }
    }

    nonisolated func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithError error: Error
    ) {
        Task { @MainActor in
            let nsError = error as NSError
            if nsError.domain == ASAuthorizationError.errorDomain,
               nsError.code == ASAuthorizationError.canceled.rawValue
            {
                continuation?.resume(throwing: AppleSignInError.cancelled)
            } else {
                continuation?.resume(throwing: AppleSignInError.underlying(error.localizedDescription))
            }
            continuation = nil
        }
    }
}
