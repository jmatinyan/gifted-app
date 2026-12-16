import Foundation

enum GiftError: LocalizedError {
    case offline
    case server(String)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .offline: "GIFTED can't reach its server. Check your connection and try again."
        case .server(let message): message
        case .badResponse: "The printer jammed. Try again."
        }
    }
}

/// Talks to the GIFTED server, which talks to the Claude API.
/// The API key stays on the server and never ships in the app.
struct GiftClient {
    var baseURL = Config.serverURL
    var token = Config.appToken
    var session = URLSession.shared

    func picks(for request: GiftRequest) async throws -> GiftPicksResponse {
        var http = URLRequest(url: baseURL.appendingPathComponent("v1/picks"))
        http.httpMethod = "POST"
        http.timeoutInterval = 90
        http.setValue("application/json", forHTTPHeaderField: "Content-Type")
        http.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        http.httpBody = try JSONEncoder().encode(request)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: http)
        } catch let error as URLError where error.code != .cancelled {
            throw GiftError.offline
        }

        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw GiftError.badResponse }
        guard (200..<300).contains(status) else {
            struct ServerError: Decodable { var error: String?; var message: String? }
            let body = try? JSONDecoder().decode(ServerError.self, from: data)
            if let message = body?.message { throw GiftError.server(message) }
            switch status {
            case 401: throw GiftError.server("The app and server tokens don't match. Check APP_TOKEN.")
            case 500 where body?.error == "server_setup": throw GiftError.server("The server's Claude API key isn't set up yet.")
            default: throw GiftError.badResponse
            }
        }

        do {
            let decoded = try JSONDecoder().decode(GiftPicksResponse.self, from: data)
            guard !decoded.picks.isEmpty else { throw GiftError.badResponse }
            return decoded
        } catch {
            throw GiftError.badResponse
        }
    }
}
