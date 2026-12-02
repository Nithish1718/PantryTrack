import Foundation
import LocalAuthentication
import Security

struct BiometricVault {
    private static let service = "org.larder.pantry.session"

    struct Capability {
        let title: String
        let symbol: String
    }

    static var capability: Capability? {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else {
            return nil
        }
        if context.biometryType == .faceID {
            return Capability(title: "Face ID", symbol: "faceid")
        }
        if context.biometryType == .touchID {
            return Capability(title: "Touch ID", symbol: "touchid")
        }
        return nil
    }

    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: "biometric-session"]
    }

    static func save(_ session: AccountSession) throws {
        guard let control = SecAccessControlCreateWithFlags(
            nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, .biometryCurrentSet, nil
        ) else {
            throw failure
        }
        let data = try JSONEncoder().encode(session)
        clear()
        var attributes = query
        attributes[kSecAttrAccessControl as String] = control
        attributes[kSecValueData as String] = data
        guard SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess else { throw failure }
    }

    static func unlock(reason: String) async throws -> AccountSession {
        try await Task.detached(priority: .userInitiated) {
            let context = LAContext()
            context.localizedReason = reason
            context.localizedFallbackTitle = "Use Password"
            var attributes = query
            attributes[kSecReturnData as String] = true
            attributes[kSecMatchLimit as String] = kSecMatchLimitOne
            attributes[kSecUseAuthenticationContext as String] = context
            var result: CFTypeRef?
            let status = SecItemCopyMatching(attributes as CFDictionary, &result)
            if status == errSecUserCanceled {
                throw CancellationError()
            }
            guard status == errSecSuccess, let data = result as? Data else { throw failure }
            return try JSONDecoder().decode(AccountSession.self, from: data)
        }.value
    }

    static func clear() {
        _ = SecItemDelete(query as CFDictionary)
    }

    private static var failure: APIError {
        APIError(status: 0, message: "Biometric unlock is unavailable. Sign in with your password.")
    }
}
