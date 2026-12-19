import Foundation

/// Where GIFTED's accounts and synced data live.
/// The publishable key is made to ship inside apps. The database's row level
/// security keeps each person's people and receipts to themselves.
enum SupabaseConfig {
    static let url = URL(string: "https://sbadxyxnokkuvbyjcpjc.supabase.co")!
    static let publishableKey = "sb_publishable_LwOhCcEgjQhlWpRtOWi2Sw_0lfX2iuP"
}

/// A signed-in session. Saved in the Keychain by Account.
struct AuthSession: Codable, Equatable {
    var accessToken: String
    var refreshToken: String
    var expiresAt: Date
    var userID: String
    var email: String?
    /// The name the sign-in shared, like the one on a Google account.
    var name: String? = nil

    /// True a minute before the access token runs out, so it gets refreshed in time.
    var needsRefresh: Bool { expiresAt.timeIntervalSinceNow < 60 }
}

enum SupabaseError: LocalizedError {
    case offline
    case signedOut
    /// The account exists but its email hasn't been confirmed yet.
    case needsConfirming
    case message(String)

    var errorDescription: String? {
        switch self {
        case .offline: L("GIFTED can't reach your account right now. Check your internet and try again.", "GIFTED сейчас не может связаться с аккаунтом. Проверьте интернет и попробуйте снова.")
        case .signedOut: L("You're signed out. Sign in again to sync.", "Вы вышли из аккаунта. Войдите снова, чтобы синхронизировать.")
        case .needsConfirming: L("Confirm your email first. Tap the link in the email GIFTED sent you.", "Сначала подтвердите почту. Нажмите ссылку в письме от GIFTED.")
        case .message(let text): text
        }
    }
}

/// Talks to Supabase's web API directly, so the app needs no extra packages.
struct SupabaseClient {
    private let session = URLSession.shared

    // MARK: Email and password

    /// Where links in GIFTED's emails send you: back into the app.
    static let emailLinkReturn = "gifted://auth-callback"

    /// Adds the return link, so tapping the link in an email opens the app.
    private static func returning(_ path: String) -> String {
        let value = emailLinkReturn.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? emailLinkReturn
        return path + (path.contains("?") ? "&" : "?") + "redirect_to=" + value
    }

    /// Makes a new account. Returns a session right away, or nil when the
    /// email has to be confirmed with the link in the welcome email first.
    func signUp(email: String, password: String, name: String) async throws -> AuthSession? {
        let data = try await send(Self.returning("auth/v1/signup"), body: [
            "email": email,
            "password": password,
            "data": ["name": name],
        ])
        return try? Self.decodeSession(data)
    }

    func signIn(email: String, password: String) async throws -> AuthSession {
        try await sessionFrom("auth/v1/token?grant_type=password", body: ["email": email, "password": password])
    }

    /// Emails a link that opens the app so you can set a new password.
    func sendPasswordReset(to email: String) async throws {
        _ = try await send(Self.returning("auth/v1/recover"), body: ["email": email])
    }

    /// Saves a new password for the signed-in person.
    func setPassword(_ newPassword: String, token: String) async throws {
        _ = try await send("auth/v1/user", method: "PUT", token: token, body: ["password": newPassword])
    }

    /// Sends the welcome email again.
    func resendConfirmation(to email: String) async throws {
        _ = try await send(Self.returning("auth/v1/resend"), body: ["type": "signup", "email": email])
    }

    /// Emails a one-time link that signs you in. New emails get an account made for them.
    func sendSignInLink(to email: String) async throws {
        _ = try await send(Self.returning("auth/v1/otp"), body: ["email": email, "create_user": true])
    }

    /// Who a fresh token from an email link belongs to.
    func user(token: String) async throws -> (id: String, email: String?, name: String?) {
        let data = try await send("auth/v1/user", method: "GET", token: token)
        let user = try JSONDecoder().decode(SessionReply.User.self, from: data)
        return (user.id, user.email, user.displayName)
    }

    // MARK: Apple and Google

    /// Trades Apple's identity token for a session.
    func signInWithApple(idToken: String, nonce: String) async throws -> AuthSession {
        try await sessionFrom("auth/v1/token?grant_type=id_token", body: [
            "provider": "apple",
            "id_token": idToken,
            "nonce": nonce,
        ])
    }

    /// The page that starts Google sign-in. It comes back to the app with a code.
    func googleSignInURL(redirect: String, codeChallenge: String) -> URL {
        var parts = URLComponents(url: SupabaseConfig.url.appendingPathComponent("auth/v1/authorize"), resolvingAgainstBaseURL: false)!
        parts.queryItems = [
            URLQueryItem(name: "provider", value: "google"),
            URLQueryItem(name: "redirect_to", value: redirect),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "s256"),
        ]
        return parts.url!
    }

    /// Trades the code Google sign-in returned for a session.
    func exchange(code: String, verifier: String) async throws -> AuthSession {
        try await sessionFrom("auth/v1/token?grant_type=pkce", body: ["auth_code": code, "code_verifier": verifier])
    }

    func refresh(_ old: AuthSession) async throws -> AuthSession {
        try await sessionFrom("auth/v1/token?grant_type=refresh_token", body: ["refresh_token": old.refreshToken])
    }

    func signOut(token: String) async {
        _ = try? await send("auth/v1/logout", token: token, body: [:])
    }

    /// Deletes the account and, with it, everything synced to it.
    func deleteAccount(token: String) async throws {
        _ = try await send("rest/v1/rpc/delete_my_account", token: token, body: [:])
    }

    // MARK: Data

    /// Reads every row of a table that belongs to the signed-in person.
    func fetch<T: Decodable>(_ table: String, token: String) async throws -> [T] {
        let data = try await send("rest/v1/\(table)?select=data", method: "GET", token: token)
        return try JSONDecoder().decode([Row<T>].self, from: data).map(\.data)
    }

    /// Adds new rows and updates ones that are already there.
    func upsert<T: Encodable & Identifiable>(_ table: String, _ items: [T], token: String) async throws where T.ID == UUID {
        guard !items.isEmpty else { return }
        let rows = items.map { UploadRow(id: $0.id, data: $0) }
        _ = try await send(
            "rest/v1/\(table)",
            token: token,
            json: try JSONEncoder().encode(rows),
            prefer: "resolution=merge-duplicates,return=minimal"
        )
    }

    /// Removes the person's rows that aren't in the list anymore.
    func deleteMissing(_ table: String, keeping ids: [UUID], userID: String, token: String) async throws {
        var path = "rest/v1/\(table)?user_id=eq.\(userID)"
        if !ids.isEmpty {
            path += "&id=not.in.(\(ids.map(\.uuidString).joined(separator: ",")))"
        }
        _ = try await send(path, method: "DELETE", token: token)
    }

    // MARK: Requests

    private struct Row<T: Decodable>: Decodable { let data: T }

    private struct UploadRow<T: Encodable>: Encodable {
        let id: UUID
        let data: T
    }

    private struct SessionReply: Decodable {
        struct User: Decodable {
            struct Metadata: Decodable {
                let full_name: String?
                let name: String?
                let given_name: String?
            }
            let id: String
            let email: String?
            let user_metadata: Metadata?

            /// Google sends the whole name as full_name or name.
            var displayName: String? {
                let m = user_metadata
                let found = [m?.full_name, m?.name, m?.given_name]
                    .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .first { !$0.isEmpty }
                return found
            }
        }
        let access_token: String
        let refresh_token: String
        let expires_in: Double
        let user: User
    }

    private struct ErrorReply: Decodable {
        let msg: String?
        let message: String?
        let error_description: String?
        let error_code: String?
    }

    private func sessionFrom(_ path: String, body: [String: Any]) async throws -> AuthSession {
        try Self.decodeSession(try await send(path, body: body))
    }

    private static func decodeSession(_ data: Data) throws -> AuthSession {
        let reply = try JSONDecoder().decode(SessionReply.self, from: data)
        return AuthSession(
            accessToken: reply.access_token,
            refreshToken: reply.refresh_token,
            expiresAt: Date.now.addingTimeInterval(reply.expires_in),
            userID: reply.user.id,
            email: reply.user.email,
            name: reply.user.displayName
        )
    }

    private func send(
        _ path: String,
        method: String = "POST",
        token: String? = nil,
        body: [String: Any]? = nil,
        json: Data? = nil,
        prefer: String? = nil
    ) async throws -> Data {
        guard let url = URL(string: path, relativeTo: SupabaseConfig.url) else {
            throw SupabaseError.message(L("That request didn't make sense.", "Этот запрос не получился."))
        }
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.httpMethod = method
        request.setValue(SupabaseConfig.publishableKey, forHTTPHeaderField: "apikey")
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let prefer { request.setValue(prefer, forHTTPHeaderField: "Prefer") }
        if let body { request.httpBody = try JSONSerialization.data(withJSONObject: body) }
        if let json { request.httpBody = json }
        if request.httpBody != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw SupabaseError.offline
        }

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            if status == 401, token != nil { throw SupabaseError.signedOut }
            let reply = try? JSONDecoder().decode(ErrorReply.self, from: data)
            let text = reply?.msg ?? reply?.error_description ?? reply?.message
            if reply?.error_code == "email_not_confirmed" || (text ?? "").lowercased().contains("not confirmed") {
                throw SupabaseError.needsConfirming
            }
            throw SupabaseError.message(Self.friendly(text, code: reply?.error_code, status: status))
        }
        return data
    }

    /// Turns Supabase's wording into something a person can act on.
    private static func friendly(_ text: String?, code: String?, status: Int) -> String {
        let lower = (text ?? "").lowercased()
        if code == "invalid_credentials" || lower.contains("invalid login") {
            return L("That email and password don't match. Check them, or reset your password.", "Почта и пароль не совпадают. Проверьте их или сбросьте пароль.")
        }
        if code == "user_already_exists" || code == "email_exists" || lower.contains("already registered") {
            return L("There's already an account with that email. Sign in instead.", "Аккаунт с этой почтой уже есть. Лучше войдите.")
        }
        if code == "weak_password" || lower.contains("password should") {
            return L("Pick a longer password, at least 8 characters.", "Придумайте пароль подлиннее, не меньше 8 символов.")
        }
        if code == "provider_disabled" || lower.contains("provider is not enabled") {
            return L("That way of signing in isn't turned on yet.", "Этот способ входа пока не включён.")
        }
        if status == 429 || lower.contains("rate limit") || lower.contains("seconds") {
            return L("Too many emails were sent just now. Wait a few minutes, then try again.", "Только что отправлено слишком много писем. Подождите несколько минут и попробуйте снова.")
        }
        if lower.contains("expired") || lower.contains("invalid") {
            return L("That link didn't work or ran out. Send yourself a new one.", "Ссылка не сработала или устарела. Отправьте себе новую.")
        }
        if lower.contains("email") && lower.contains("valid") {
            return L("That email doesn't look right.", "Почта выглядит неправильно.")
        }
        return text ?? L("Something went wrong with your account. Try again.", "С аккаунтом что-то пошло не так. Попробуйте снова.")
    }
}
