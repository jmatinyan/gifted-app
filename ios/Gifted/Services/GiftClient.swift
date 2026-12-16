import Foundation

enum GiftError: LocalizedError {
    case badAddress
    case offline(String)
    case server(String)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .badAddress:
            "The server address in Account > Server doesn't look right. It should look like http://localhost:8787."
        case .offline(let address):
            "GIFTED can't reach its server at \(address). Make sure the server is running on your Mac (npm run dev in the server folder). On a real iPhone, set your Mac's Wi-Fi address in Account > Server."
        case .server(let message):
            message
        case .badResponse:
            "The printer jammed. Try again."
        }
    }
}

/// Talks to the GIFTED server, which talks to the Claude API.
/// The API key stays on the server and never ships in the app.
struct GiftClient {
    var settings = ServerSettings.shared
    var session = URLSession.shared

    func picks(for request: GiftRequest) async throws -> GiftPicksResponse {
        var http = try makeRequest(path: "v1/picks", timeout: 90)
        http.httpMethod = "POST"
        http.setValue("application/json", forHTTPHeaderField: "Content-Type")
        http.httpBody = try JSONEncoder().encode(request)

        let data = try await send(http)
        do {
            let decoded = try JSONDecoder().decode(GiftPicksResponse.self, from: data)
            guard !decoded.picks.isEmpty else { throw GiftError.badResponse }
            return decoded
        } catch {
            throw GiftError.badResponse
        }
    }

    /// Checks the address and the token. Used by "Test connection".
    func ping() async throws {
        var http = try makeRequest(path: "v1/ping", timeout: 8)
        http.httpMethod = "GET"
        _ = try await send(http)
    }

    // MARK: Pieces

    private func makeRequest(path: String, timeout: TimeInterval) throws -> URLRequest {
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
            throw GiftError.server("The server took too long to answer. Try again.")
        } catch {
            throw GiftError.offline(settings.displayAddress)
        }

        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw GiftError.badResponse }
        guard (200..<300).contains(status) else {
            struct ServerError: Decodable { var error: String?; var message: String? }
            let body = try? JSONDecoder().decode(ServerError.self, from: data)
            if let message = body?.message { throw GiftError.server(message) }
            switch status {
            case 401:
                throw GiftError.server("The server was reached, but the app's token doesn't match APP_TOKEN in server/.env. Fix it in Account > Server.")
            case 404:
                throw GiftError.server("Something answered at \(settings.displayAddress), but it isn't the GIFTED server. Check the address and port.")
            case 500 where body?.error == "server_setup":
                throw GiftError.server("The server can't sign in to Claude yet. Run ant auth login on your Mac or add ANTHROPIC_API_KEY to server/.env.")
            default:
                throw GiftError.badResponse
            }
        }
        return data
    }
}
