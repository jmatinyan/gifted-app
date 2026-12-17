import Foundation
import Security

/// Keeps small secrets, like the sign-in session, in the iPhone's Keychain.
enum Keychain {
    private static let service = "com.jmatinyan.gifted"

    static func load(_ key: String) -> Data? {
        var query = baseQuery(key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    /// Saves the data, or removes the item when the data is nil.
    static func save(_ data: Data?, for key: String) {
        SecItemDelete(baseQuery(key) as CFDictionary)
        guard let data else { return }
        var item = baseQuery(key)
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(item as CFDictionary, nil)
    }

    private static func baseQuery(_ key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
    }
}
