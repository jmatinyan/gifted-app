import AuthenticationServices
import SwiftUI

/// The Apple and Google sign-in buttons.
struct SocialSignIn: View {
    @Environment(Account.self) private var account

    @State private var isWorking = false
    @State private var problem: String?

    var body: some View {
        VStack(spacing: 10) {
            SignInWithAppleButton(.continue) { request in
                // Apple gets the hashed nonce, Supabase checks it against the plain one.
                let plain = AuthCrypto.randomString()
                AppleNonce.current = plain
                request.requestedScopes = [.fullName, .email]
                request.nonce = AuthCrypto.sha256Hex(plain)
            } onCompletion: { result in
                finishApple(result)
            }
            .signInWithAppleButtonStyle(.black)
            .frame(height: 50)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .disabled(isWorking)

            Button(action: google) {
                HStack(spacing: 10) {
                    GoogleMark()
                    Text(L("Continue with Google", "Войти через Google"))
                }
            }
            .buttonStyle(.giftedSecondary)
            .disabled(isWorking)

            if isWorking {
                ProgressView().tint(Palette.espresso)
            }
            if let problem {
                Text(problem)
                    .font(.giftedText(13))
                    .foregroundStyle(Palette.deepPink)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func finishApple(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code == .canceled { return }
            problem = L("Apple sign-in didn't finish. Try again.", "Вход через Apple не завершился. Попробуйте снова.")
        case .success(let authorization):
            guard
                let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                let tokenData = credential.identityToken,
                let token = String(data: tokenData, encoding: .utf8)
            else {
                problem = L("Apple didn't send what GIFTED needs. Try again.", "Apple не прислал нужные данные. Попробуйте снова.")
                return
            }
            let plain = AppleNonce.current
            run {
                try await account.signInWithApple(idToken: token, nonce: plain, name: credential.fullName)
            }
        }
    }

    private func google() {
        run { try await account.signInWithGoogle() }
    }

    private func run(_ work: @escaping () async throws -> Void) {
        isWorking = true
        problem = nil
        Task {
            do {
                try await work()
            } catch is CancellationError {
            } catch {
                problem = (error as? LocalizedError)?.errorDescription ?? L("That didn't work. Try again.", "Не получилось. Попробуйте снова.")
            }
            isWorking = false
        }
    }
}

/// Holds the plain nonce from the moment Apple's sheet opens until it answers.
/// It lives outside the button, so the screen redrawing behind Apple's sheet
/// can't swap it for a new one. A swapped nonce is what made Supabase say
/// "Nonces mismatch".
private enum AppleNonce {
    static var current = ""
}

/// A simple four-color G, drawn so the app needs no image file.
private struct GoogleMark: View {
    var body: some View {
        Text("G")
            .font(.system(size: 18, weight: .bold, design: .rounded))
            .foregroundStyle(
                AngularGradient(
                    colors: [.red, .yellow, .green, .blue, .red],
                    center: .center
                )
            )
            .frame(width: 20, height: 20)
    }
}
