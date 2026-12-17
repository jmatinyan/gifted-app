import Foundation
import Observation

/// Who is signed in. You can sign in with Apple, Google, an email and
/// password, or a code GIFTED emails you. The session is kept in the
/// Keychain. Your name works without signing in.
@Observable
final class Account {
    private(set) var session: AuthSession?

    /// The name GIFTED greets you by. You can set it without signing in.
    var displayName: String {
        didSet { UserDefaults.standard.set(displayName, forKey: nameKey) }
    }

    @ObservationIgnored private let client = SupabaseClient()
    @ObservationIgnored private var refreshing: Task<AuthSession, Error>?
    private let nameKey = "gifted.account.displayName"
    private let sessionKey = "session"

    init() {
        displayName = UserDefaults.standard.string(forKey: nameKey) ?? ""
        if let data = Keychain.load(sessionKey) {
            session = try? JSONDecoder().decode(AuthSession.self, from: data)
        }
    }

    var isSignedIn: Bool { session != nil }
    var email: String? { session?.email }

    /// Your first name, from the name you typed.
    var firstName: String? {
        displayName.split(separator: " ").first.map(String.init)
    }

    // MARK: Email and password

    /// Makes a new account. Returns true when you're signed in right away, and
    /// false when you need to type the code from the welcome email first.
    func createAccount(name: String, email: String, password: String) async throws -> Bool {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanName.isEmpty { displayName = cleanName }
        guard let newSession = try await client.signUp(email: email, password: password, name: cleanName) else {
            return false
        }
        set(newSession)
        return true
    }

    func signIn(email: String, password: String) async throws {
        set(try await client.signIn(email: email, password: password))
    }

    func confirmAccount(email: String, code: String) async throws {
        set(try await client.confirmSignUp(email: email, code: code))
    }

    func resendConfirmation(to email: String) async throws {
        try await client.resendConfirmation(to: email)
    }

    func sendPasswordReset(to email: String) async throws {
        try await client.sendPasswordReset(to: email)
    }

    func resetPassword(email: String, code: String, newPassword: String) async throws {
        set(try await client.resetPassword(email: email, code: code, newPassword: newPassword))
    }

    // MARK: Apple and Google

    func signInWithApple(idToken: String, nonce: String, name: PersonNameComponents?) async throws {
        set(try await client.signInWithApple(idToken: idToken, nonce: nonce))
        // Apple only shares the name the very first time.
        if displayName.isEmpty, let name {
            displayName = PersonNameComponentsFormatter().string(from: name)
        }
    }

    @MainActor
    func signInWithGoogle() async throws {
        let verifier = AuthCrypto.randomString()
        let url = client.googleSignInURL(
            redirect: WebSignIn.redirect,
            codeChallenge: AuthCrypto.sha256Base64URL(verifier)
        )
        let web = WebSignIn()
        let callback = try await web.open(url)
        withExtendedLifetime(web) {}
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard let code = items.first(where: { $0.name == "code" })?.value else {
            let reason = items.first(where: { $0.name == "error_description" })?.value
            throw SupabaseError.message(reason ?? "Google sign-in didn't finish. Try again.")
        }
        set(try await client.exchange(code: code, verifier: verifier))
    }

    // MARK: Email codes

    func sendCode(to email: String) async throws {
        try await client.sendCode(to: email)
    }

    func signIn(email: String, code: String) async throws {
        set(try await client.verify(email: email, code: code))
    }

    func signOut() {
        guard let token = session?.accessToken else { return }
        set(nil)
        Task { await client.signOut(token: token) }
    }

    /// Deletes the account and everything synced to it, then signs out.
    func deleteAccount() async throws {
        try await client.deleteAccount(token: try await accessToken())
        set(nil)
    }

    /// Signs out and forgets the name too.
    func forgetEverything() {
        signOut()
        displayName = ""
    }

    /// A fresh access token, refreshed first when it's about to run out.
    func accessToken() async throws -> String {
        guard let current = session else { throw SupabaseError.signedOut }
        guard current.needsRefresh else { return current.accessToken }

        // Two syncs at once share one refresh.
        let task = refreshing ?? Task { try await client.refresh(current) }
        refreshing = task
        defer { refreshing = nil }
        do {
            let fresh = try await task.value
            set(fresh)
            return fresh.accessToken
        } catch SupabaseError.offline {
            throw SupabaseError.offline
        } catch {
            // The refresh token was turned down, so this session is over.
            set(nil)
            throw SupabaseError.signedOut
        }
    }

    // MARK: Saving

    private func set(_ newSession: AuthSession?) {
        session = newSession
        Keychain.save(newSession.flatMap { try? JSONEncoder().encode($0) }, for: sessionKey)
    }
}
