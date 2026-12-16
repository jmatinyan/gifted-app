import AuthenticationServices
import Foundation
import Observation

/// Who is signed in. For now only Sign in with Apple works; it keeps the
/// user's Apple id and name on this phone. Google and email come later.
@Observable
final class Account {
    struct User: Codable, Equatable {
        var appleID: String
        var name: String?
        var email: String?
    }

    private(set) var user: User?
    var lastError: String?

    private let key = "gifted.account.user"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode(User.self, from: data) {
            user = saved
        }
    }

    var isSignedIn: Bool { user != nil }

    /// Configures the Apple button's request.
    func prepare(_ request: ASAuthorizationAppleIDRequest) {
        request.requestedScopes = [.fullName, .email]
    }

    /// Handles what the Apple button returns.
    func finish(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let auth):
            guard let credential = auth.credential as? ASAuthorizationAppleIDCredential else { return }
            // Apple sends the name and email only the first time, so keep any we already have.
            let name = [credential.fullName?.givenName, credential.fullName?.familyName]
                .compactMap { $0 }
                .joined(separator: " ")
            set(User(
                appleID: credential.user,
                name: name.isEmpty ? user?.name : name,
                email: credential.email ?? user?.email
            ))
            lastError = nil
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code == .canceled { return }
            lastError = "Sign in with Apple didn't finish. You can try again or keep going without it."
        }
    }

    func signOut() {
        set(nil)
    }

    private func set(_ newUser: User?) {
        user = newUser
        if let newUser, let data = try? JSONEncoder().encode(newUser) {
            UserDefaults.standard.set(data, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
