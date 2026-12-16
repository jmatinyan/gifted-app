import Foundation

enum Config {
    /// Where the GIFTED server runs when the app starts for the first time.
    /// The iOS Simulator can reach your Mac at localhost.
    /// On a real iPhone, change it in the app under Account > Server to the
    /// address the server prints when it starts, like http://192.168.1.20:8787.
    static let serverURL = "http://localhost:8787"

    /// Must match APP_TOKEN in server/.env. You can also change it in the app.
    static let appToken = "change-me"
}
