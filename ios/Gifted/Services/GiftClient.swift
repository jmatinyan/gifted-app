import Foundation

enum GiftError: LocalizedError {
    case badAddress
    case offline(String)
    case noInternet
    case server(String)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .badAddress:
            L("The server address in Account > Server doesn't look right. It should look like http://localhost:8787.", "Адрес сервера в «Аккаунт > Сервер» выглядит неправильно. Он должен быть похож на http://localhost:8787.")
        case .offline(let address):
            L("GIFTED can't reach its server at \(address). Make sure the server is running on your Mac (npm run dev in the server folder). On a real iPhone, set your Mac's Wi-Fi address in Account > Server.", "GIFTED не может связаться с сервером по адресу \(address). Проверьте, что сервер запущен на Mac (npm run dev в папке server). На iPhone укажите Wi-Fi адрес Mac в «Аккаунт > Сервер».")
        case .noInternet:
            L("GIFTED can't reach its server. Check your internet connection and try again.", "GIFTED не может связаться с сервером. Проверьте подключение к интернету и попробуйте снова.")
        case .server(let message):
            message
        case .badResponse:
            L("The printer jammed. Try again.", "Принтер зажевал чек. Попробуйте снова.")
        }
    }
}

/// Talks to the GIFTED server, which talks to the Claude API.
/// The API key stays on the server and never ships in the app.
/// Normally that's the online server in Supabase, which only answers people who are signed in.
struct GiftClient {
    var settings = ServerSettings.shared
    var session = URLSession.shared
    /// The signed-in person's token. The online server needs it; the Mac server doesn't.
    var accessToken: String?

    /// GIFTED's online server: a Supabase Edge Function.
    static let onlineURL = SupabaseConfig.url.appendingPathComponent("functions/v1/gift-picks")

    func picks(for request: GiftRequest) async throws -> GiftPicksResponse {
        var http = try makeRequest(path: "v1/picks", timeout: 90)
        http.httpMethod = "POST"
        http.setValue("application/json", forHTTPHeaderField: "Content-Type")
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

    /// Checks that the server answers and is ready. Used by "Test connection".
    func ping() async throws {
        var http = try makeRequest(path: "v1/ping", timeout: 8)
        http.httpMethod = "GET"
        let data = try await send(http)
        struct Health: Decodable { var ready: Bool? }
        if !settings.useMacServer, (try? JSONDecoder().decode(Health.self, from: data))?.ready == false {
            throw GiftError.server(Self.setupMessage)
        }
    }

    private static var setupMessage: String {
        L("GIFTED's server can't reach Claude yet. Add ANTHROPIC_API_KEY in Supabase under Edge Functions, Secrets.", "Сервер GIFTED пока не может связаться с Claude. Добавьте ANTHROPIC_API_KEY в Supabase в разделе Edge Functions, Secrets.")
    }

    /// Russian wording for the server's own messages, by their error code.
    private static let russian = [
        "rate_limited": "Слишком много идей за час. Попробуйте чуть позже.",
        "declined": "GIFTED не смог напечатать идеи для этого запроса. Попробуйте изменить детали.",
        "no_picks": "Принтер зажевал чек. Попробуйте снова.",
        "upstream": "Принтер зажевал чек. Попробуйте снова.",
        "busy": "GIFTED сейчас занят. Попробуйте через минуту.",
        "server_setup": "Сервер пока не может связаться с Claude. Проверьте ANTHROPIC_API_KEY.",
        "signed_out": "Войдите, чтобы увидеть идеи.",
    ]

    // MARK: Pieces

    private func makeRequest(path: String, timeout: TimeInterval) throws -> URLRequest {
        if !settings.useMacServer {
            var http = URLRequest(url: Self.onlineURL)
            http.timeoutInterval = timeout
            http.setValue(SupabaseConfig.publishableKey, forHTTPHeaderField: "apikey")
            if let accessToken {
                http.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
            }
            return http
        }
        guard let base = settings.url else { throw GiftError.badAddress }
        var http = URLRequest(url: base.appendingPathComponent(path))
        http.timeoutInterval = timeout
        http.setValue("Bearer \(settings.token)", forHTTPHeaderField: "Authorization")
        return http
    }

    private func send(_ http: URLRequest) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: http)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch let error as URLError where error.code == .timedOut && http.timeoutInterval > 30 {
            throw GiftError.server(L("The server took too long to answer. Try again.", "Сервер слишком долго не отвечал. Попробуйте снова."))
        } catch {
            throw settings.useMacServer ? GiftError.offline(settings.displayAddress) : GiftError.noInternet
        }

        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw GiftError.badResponse }
        guard (200..<300).contains(status) else {
            struct ServerError: Decodable { var error: String?; var message: String? }
            let body = try? JSONDecoder().decode(ServerError.self, from: data)
            if let message = body?.message {
                throw GiftError.server(LanguageSettings.shared.isRussian ? Self.russian[body?.error ?? ""] ?? message : message)
            }
            switch status {
            case 401:
                throw GiftError.server(L("The server was reached, but the app's token doesn't match APP_TOKEN in server/.env. Fix it in Account > Server.", "Сервер найден, но токен приложения не совпадает с APP_TOKEN в server/.env. Исправьте его в «Аккаунт > Сервер»."))
            case 404:
                throw GiftError.server(L("Something answered at \(settings.displayAddress), but it isn't the GIFTED server. Check the address and port.", "По адресу \(settings.displayAddress) что-то ответило, но это не сервер GIFTED. Проверьте адрес и порт."))
            case 500 where body?.error == "server_setup":
                throw GiftError.server(L("The server can't sign in to Claude yet. Run ant auth login on your Mac or add ANTHROPIC_API_KEY to server/.env.", "Сервер пока не может войти в Claude. Выполните ant auth login на Mac или добавьте ANTHROPIC_API_KEY в server/.env."))
            default:
                throw GiftError.badResponse
            }
        }
        return data
    }
}
