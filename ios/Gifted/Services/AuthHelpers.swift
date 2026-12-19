import AuthenticationServices
import CryptoKit
import Foundation
import UIKit

/// Random strings and hashes that keep Apple and Google sign-in safe.
enum AuthCrypto {
    /// A random string, safe to put in a web address.
    static func randomString(bytes: Int = 32) -> String {
        var data = Data(count: bytes)
        _ = data.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, bytes, $0.baseAddress!) }
        return base64URL(data)
    }

    /// SHA-256 as lowercase hex, which is what Apple's nonce wants.
    static func sha256Hex(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    /// SHA-256 in web-safe base64, which is what Google's code challenge wants.
    static func sha256Base64URL(_ text: String) -> String {
        base64URL(Data(SHA256.hash(data: Data(text.utf8))))
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

/// Opens a sign-in web page in a secure sheet and waits for it to send the
/// person back to GIFTED. Used for Google.
final class WebSignIn: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let scheme = "gifted"
    static let redirect = "gifted://auth-callback"

    private var session: ASWebAuthenticationSession?

    @MainActor
    func open(_ url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: Self.scheme) { callback, error in
                if let callback {
                    continuation.resume(returning: callback)
                } else if let error = error as? ASWebAuthenticationSessionError, error.code == .canceledLogin {
                    continuation.resume(throwing: CancellationError())
                } else {
                    continuation.resume(throwing: SupabaseError.message(L("Google sign-in didn't finish. Try again.", "Вход через Google не завершился. Попробуйте снова.")))
                }
            }
            session.presentationContextProvider = self
            self.session = session
            if !session.start() {
                continuation.resume(throwing: SupabaseError.message(L("Google sign-in couldn't open. Try again.", "Не удалось открыть вход через Google. Попробуйте снова.")))
            }
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        return windows.first(where: \.isKeyWindow) ?? windows.first ?? ASPresentationAnchor()
    }
}
