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

    /// The name GIFTED greets you by. You can set it without signing in.
    var displayName: String {
        didSet { UserDefaults.standard.set(displayName, forKey: nameKey) }
    }

    private let key = "gifted.account.user"
    private let nameKey = "gifted.account.displayName"

    init() {
        displayName = UserDefaults.standard.string(forKey: nameKey) ?? ""
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode(User.self, from: data) {
            user = saved
        }
    }

    var isSignedIn: Bool { user != nil }

    /// Your first name, from what you typed or from Apple.
    var firstName: String? {
        let source = displayName.isEmpty ? (user?.name ?? "") : displayName
        return source.split(separator: " ").first.map(String.init)
    }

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
            if displayName.isEmpty, let name = user?.name { displayName = name }
            lastError = nil
        case .failure(let error):
            let code = (error as? ASAuthorizationError)?.code
            if code == .canceled { return }
            if code == .unknown {
                // Error 1000 almost always means the app isn't set up for Sign in with Apple yet.
                lastError = "Sign in with Apple isn't turned on for this build yet. It needs a paid Apple Developer account. You can keep going without it."
            } else {
                lastError = "Sign in with Apple didn't finish. You can try again or keep going without it."
            }
        }
    }

    func signOut() {
        set(nil)
    }

    /// Signs out and forgets the name too.
    func forgetEverything() {
        set(nil)
        displayName = ""
        lastError = nil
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
