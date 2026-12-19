import Foundation

enum GiftError: LocalizedError {
    case noInternet
    case server(String)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .noInternet:
            "GIFTED can't reach its server. Check your internet connection and try again."
        case .server(let message):
            message
        case .badResponse:
            "The printer jammed. Try again."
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

    private func send(_ http: URLRequest) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: http)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch let error as URLError where error.code == .timedOut {
            throw GiftError.server("The server took too long to answer. Try again.")
        } catch {
            throw GiftError.noInternet
        }

        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw GiftError.badResponse }
        guard (200..<300).contains(status) else {
            struct ServerError: Decodable { var error: String?; var message: String? }
            let body = try? JSONDecoder().decode(ServerError.self, from: data)
            if let message = body?.message {
                throw GiftError.server(message)
            }
            throw GiftError.badResponse
        }
        return data
    }
}
