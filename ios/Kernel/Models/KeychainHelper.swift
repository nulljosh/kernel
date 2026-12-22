import Foundation

/// Generic-password items in the **data-protection** keychain. Without
/// kSecUseDataProtectionKeychain, macOS writes to the legacy login keychain, whose ACL does not
/// match a fresh App Store download, and asks for the login password: App Review rejected
/// Lexly Mac 1.1.3 for exactly that (2.1(a)). It is already the default on iOS.
struct KeychainHelper {
    static func save(key: String, data: Data, accessible: CFString = kSecAttrAccessibleWhenUnlockedThisDeviceOnly) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecUseDataProtectionKeychain as String: true,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
            kSecAttrAccessible as String: accessible
        ]
        delete(key: key)   // by key alone: an item saved with another `accessible` would not match, and block the add
        SecItemAdd(query as CFDictionary, nil)
    }

    static func load(key: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecUseDataProtectionKeychain as String: true,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess else { return nil }
        return result as? Data
    }

    static func delete(key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecUseDataProtectionKeychain as String: true,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }
}
