import Foundation

enum Config {
    /// Where the GIFTED server runs (see server/README in the repo).
    /// The iOS Simulator can reach your Mac at localhost.
    /// On a real iPhone, use your Mac's address on the same Wi-Fi, like http://192.168.1.20:8787.
    static let serverURL = URL(string: "http://localhost:8787")!

    /// Must match APP_TOKEN in server/.env.
    static let appToken = "change-me"
}
