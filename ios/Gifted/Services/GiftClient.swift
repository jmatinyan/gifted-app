import Foundation

enum GiftError: LocalizedError {
    case noInternet
    case server(String)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .noInternet:
            L("GIFTED can't reach its server. Check your internet connection and try again.", "GIFTED не может связаться с сервером. Проверьте подключение к интернету и попробуйте снова.")
        case .server(let message):
            message
        case .badResponse:
            L("The printer jammed. Try again.", "Принтер зажевал чек. Попробуйте снова.")
        }
    }
}

/// Talks to GIFTED's online server, a Supabase Edge Function that talks to the Claude API.
/// The API key stays on the server and never ships in the app, and the server
/// only answers people who are signed in.
struct GiftClient {
    /// The signed-in person's token.
    var accessToken: String
    var session = URLSession.shared

    static let url = SupabaseConfig.url.appendingPathComponent("functions/v1/gift-picks")

    func picks(for request: GiftRequest) async throws -> GiftPicksResponse {
        var http = URLRequest(url: Self.url)
        http.httpMethod = "POST"
        http.timeoutInterval = 90
        http.setValue("application/json", forHTTPHeaderField: "Content-Type")
        http.setValue(SupabaseConfig.publishableKey, forHTTPHeaderField: "apikey")
        http.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        var body = request
        body.language = LanguageSettings.shared.current.rawValue
        http.httpBody = try JSONEncoder().encode(body)

        let data = try await send(http)
        do {
            let decoded = try JSONDecoder().decode(GiftPicksResponse.self, from: data)
            guard !decoded.picks.isEmpty else { throw GiftError.badResponse }
            return decoded
        } catch {
            throw GiftError.badResponse
        }
    }

    /// Russian wording for the server's own messages, by their error code.
    private static let russian = [
        "rate_limited": "Слишком много идей за один день. Попробуйте завтра.",
        "declined": "GIFTED не смог напечатать идеи для этого запроса. Попробуйте изменить детали.",
        "no_picks": "Принтер зажевал чек. Попробуйте снова.",
        "upstream": "Принтер зажевал чек. Попробуйте снова.",
        "server_error": "Принтер зажевал чек. Попробуйте снова.",
        "busy": "GIFTED сейчас занят. Попробуйте через минуту.",
        "server_setup": "Сервер GIFTED пока не может связаться с Claude. Попробуйте позже.",
        "signed_out": "Войдите, чтобы увидеть идеи.",
    ]

    private func send(_ http: URLRequest) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: http)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch let error as URLError where error.code == .timedOut {
            throw GiftError.server(L("The server took too long to answer. Try again.", "Сервер слишком долго не отвечал. Попробуйте снова."))
        } catch {
            throw GiftError.noInternet
        }

        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw GiftError.badResponse }
        guard (200..<300).contains(status) else {
            struct ServerError: Decodable { var error: String?; var message: String? }
            let body = try? JSONDecoder().decode(ServerError.self, from: data)
            if let message = body?.message {
                throw GiftError.server(LanguageSettings.shared.isRussian ? Self.russian[body?.error ?? ""] ?? message : message)
            }
            throw GiftError.badResponse
        }
        return data
    }
}
