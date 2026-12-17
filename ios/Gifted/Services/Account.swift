import Foundation
import Observation

/// Who is signed in. You sign in with a code GIFTED emails you, and the
/// session is kept in the Keychain. Your name works without signing in.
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

    // MARK: Signing in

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
