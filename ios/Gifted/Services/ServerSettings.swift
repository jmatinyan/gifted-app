import Foundation
import Observation

/// Which server the app uses. Normally that's GIFTED's online server in Supabase.
/// For testing, Account > Server can switch to the server on your Mac, with its
/// address and token, so trying changes on a phone needs no rebuild.
@Observable
final class ServerSettings {
    static let shared = ServerSettings()

    private let urlKey = "gifted.server.url"
    private let tokenKey = "gifted.server.token"
    private let macKey = "gifted.server.useMac"

    /// Off: the online server. On: the server running on your Mac.
    var useMacServer: Bool {
        didSet { UserDefaults.standard.set(useMacServer, forKey: macKey) }
    }

    var address: String {
        didSet { UserDefaults.standard.set(address, forKey: urlKey) }
    }

    var token: String {
        didSet { UserDefaults.standard.set(token, forKey: tokenKey) }
    }

    private init() {
        address = UserDefaults.standard.string(forKey: urlKey) ?? Config.serverURL
        token = UserDefaults.standard.string(forKey: tokenKey) ?? Config.appToken
        useMacServer = UserDefaults.standard.bool(forKey: macKey)
    }

    /// The address as a URL. Adds http:// when it's left off.
    var url: URL? {
        var text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasSuffix("/") { text.removeLast() }
        if !text.lowercased().hasPrefix("http://") && !text.lowercased().hasPrefix("https://") {
            text = "http://" + text
        }
        guard let url = URL(string: text), url.host() != nil else { return nil }
        return url
    }

    /// Shown in messages so it's clear which address the app tried.
    var displayAddress: String { url?.absoluteString ?? address }

    func resetToDefaults() {
        address = Config.serverURL
        token = Config.appToken
        useMacServer = false
    }
}
