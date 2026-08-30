import AuthenticationServices
import SwiftUI

/// Sign in with Apple entry — Traditional Chinese primary copy (NS-04).
struct SignInView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @StateObject private var apple = AppleSignInCoordinator()
    @ObservedObject private var sessionStore = AuthSessionStore.shared
    @State private var statusMessage: String?
    @State private var useMockForSimulator = false

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            VStack(alignment: .leading, spacing: 28) {
                BrandMark(size: 56)
                Text(Brand.appName)
                    .font(NorthStarType.display(40))
                    .foregroundStyle(Color.northStarParchment)

                Text("用 Apple 登入，安全保存你的命盤。")
                    .font(NorthStarType.body(16))
                    .foregroundStyle(Color.northStarParchment.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)

                SignInWithAppleButton(.signIn) { request in
                    request.requestedScopes = [.fullName, .email]
                } onCompletion: { result in
                    Task { await handleAppleButton(result) }
                }
                .signInWithAppleButtonStyle(.white)
                .frame(height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .disabled(apple.isSigningIn || environment.isAuthenticating)

                #if DEBUG
                Toggle(isOn: $useMockForSimulator) {
                    Text("模擬器 Mock 登入（開發用）")
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.85))
                }
                .tint(Color.northStarCinnabar)

                if useMockForSimulator {
                    Button {
                        Task { await signInWithMock() }
                    } label: {
                        Text(environment.isAuthenticating ? "登入中…" : "Mock Sign in with Apple")
                    }
                    .buttonStyle(NorthStarPrimaryButtonStyle())
                    .disabled(environment.isAuthenticating)
                }
                #endif

                if let statusMessage {
                    Text(statusMessage)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarCinnabar)
                }

                if sessionStore.isSignedIn, let user = sessionStore.session?.user {
                    Text("已登入 · \(user.displayName ?? user.email ?? user.appleSub)")
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold)
                }

                Spacer(minLength: 0)

                Text(Brand.privacyPromiseZh)
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.4))
            }
            .padding(24)
        }
    }

    @MainActor
    private func handleAppleButton(_ result: Result<ASAuthorization, Error>) async {
        switch result {
        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = credential.identityToken,
                  let identityToken = String(data: tokenData, encoding: .utf8)
            else {
                statusMessage = AppleSignInError.missingIdentityToken.localizedDescription
                return
            }
            let code = credential.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
            var fullName: String?
            if let name = credential.fullName {
                let formatted = PersonNameComponentsFormatter().string(from: name)
                if !formatted.isEmpty { fullName = formatted }
            }
            let appleResult = AppleSignInResult(
                identityToken: identityToken,
                authorizationCode: code,
                email: credential.email,
                fullName: fullName
            )
            await complete(appleResult)
        case .failure(let error):
            let nsError = error as NSError
            if nsError.domain == ASAuthorizationError.errorDomain,
               nsError.code == ASAuthorizationError.canceled.rawValue
            {
                statusMessage = AppleSignInError.cancelled.localizedDescription
            } else {
                statusMessage = error.localizedDescription
            }
        }
    }

    @MainActor
    private func signInWithMock() async {
        await complete(AppleSignInCoordinator.mockResult())
    }

    @MainActor
    private func complete(_ result: AppleSignInResult) async {
        statusMessage = nil
        let ok = await environment.signInWithApple(result)
        statusMessage = ok ? "登入成功" : (environment.authError ?? "登入失敗")
    }
}

#Preview {
    SignInView()
        .environmentObject(
            AppEnvironment(
                stage: .dev,
                apiBaseURL: URL(string: "http://127.0.0.1:8000")!
            )
        )
}
