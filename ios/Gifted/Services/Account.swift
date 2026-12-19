import Foundation
import Observation

/// Who is signed in. You can sign in with Apple, Google, an email and
/// password, or a one-time link GIFTED emails you. The session is kept in the
/// Keychain. Your name works without signing in.
@Observable
final class Account {
    private(set) var session: AuthSession?

    /// True after a password reset link opens the app, until a new password is saved.
    var needsNewPassword = false

    /// What went wrong with the last email link, shown on the account screen.
    var linkProblem: String?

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
    /// false when you need to tap the link in the welcome email first.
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

    func resendConfirmation(to email: String) async throws {
        try await client.resendConfirmation(to: email)
    }

    func sendPasswordReset(to email: String) async throws {
        try await client.sendPasswordReset(to: email)
    }

    func setNewPassword(_ password: String) async throws {
        try await client.setPassword(password, token: try await accessToken())
        needsNewPassword = false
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
            throw SupabaseError.message(reason ?? L("Google sign-in didn't finish. Try again.", "Вход через Google не завершился. Попробуйте снова."))
        }
        set(try await client.exchange(code: code, verifier: verifier))
    }

    // MARK: Email links

    func sendSignInLink(to email: String) async throws {
        try await client.sendSignInLink(to: email)
    }

    /// Handles a link from one of GIFTED's emails: a welcome email, a sign-in
    /// link or a password reset. Supabase sends you back with a fresh session.
    @MainActor
    func handle(_ url: URL) async {
        guard url.scheme == "gifted" else { return }
        // The session comes after the # in the link. Errors can come either way.
        var values: [String: String] = [:]
        for part in [url.query, url.fragment].compactMap({ $0 }) {
            for item in URLComponents(string: "?" + part)?.queryItems ?? [] {
                values[item.name] = item.value
            }
        }

        if let error = values["error_description"] ?? values["error"] {
            linkProblem = values["error_code"] == "otp_expired"
                ? L("That email link ran out or was already used. Send yourself a new one.", "Ссылка из письма устарела или уже использована. Отправьте себе новую.")
                : error.replacingOccurrences(of: "+", with: " ")
            return
        }
        guard let access = values["access_token"], let refresh = values["refresh_token"] else { return }

        do {
            let user = try await client.user(token: access)
            let lifetime = Double(values["expires_in"] ?? "") ?? 3600
            set(AuthSession(
                accessToken: access,
                refreshToken: refresh,
                expiresAt: Date.now.addingTimeInterval(lifetime),
                userID: user.id,
                email: user.email,
                name: user.name
            ))
            linkProblem = nil
            needsNewPassword = values["type"] == "recovery"
        } catch {
            linkProblem = (error as? LocalizedError)?.errorDescription ?? L("That email link didn't work. Try again.", "Ссылка из письма не сработала. Попробуйте снова.")
        }
    }

    func signOut() {
        needsNewPassword = false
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
        // Fills in your name from Google (or the account) if you haven't typed one.
        if displayName.trimmingCharacters(in: .whitespaces).isEmpty, let name = newSession?.name, !name.isEmpty {
            displayName = name
        }
        Keychain.save(newSession.flatMap { try? JSONEncoder().encode($0) }, for: sessionKey)
    }
}
