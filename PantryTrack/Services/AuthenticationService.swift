import CommonCrypto
import Foundation
import LocalAuthentication
import Security

struct AuthenticationService {
    private var credentialQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Bundle.main.bundleIdentifier ?? "com.pantrytrack.app",
            kSecAttrAccount as String: "pantry-password"
        ]
    }

    private struct Credential: Codable {
        let salt: Data
        let verifier: Data
    }

    func hasPassword() throws -> Bool {
        try readCredential() != nil
    }

    func setUp(password: String) throws {
        var salt = Data(count: 16)
        let status = salt.withUnsafeMutableBytes { bytes -> OSStatus in
            guard let address = bytes.baseAddress else { return errSecParam }
            return SecRandomCopyBytes(kSecRandomDefault, bytes.count, address)
        }
        guard status == errSecSuccess else { throw AuthError.credentialUnavailable }

        let credential = Credential(salt: salt, verifier: try derive(password, salt: salt))
        var query = credentialQuery
        query[kSecValueData as String] = try JSONEncoder().encode(credential)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        guard SecItemAdd(query as CFDictionary, nil) == errSecSuccess else {
            throw AuthError.credentialUnavailable
        }
    }

    func verify(password: String) throws {
        guard let credential = try readCredential() else { throw AuthError.credentialUnavailable }
        let candidate = try derive(password, salt: credential.salt)
        guard candidate.count == credential.verifier.count else { throw AuthError.credentialUnavailable }
        let difference = zip(candidate, credential.verifier).reduce(UInt8(0)) { result, bytes in
            result | (bytes.0 ^ bytes.1)
        }
        guard difference == 0 else { throw AuthError.incorrectPassword }
    }

    var biometricOption: (title: String, icon: String)? {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else {
            return nil
        }
        switch context.biometryType {
        case .faceID: return ("Unlock with Face ID", "faceid")
        case .touchID: return ("Unlock with Touch ID", "touchid")
        default: return nil
        }
    }

    func authenticateWithBiometrics() async throws -> Bool {
        let context = LAContext()
        context.localizedFallbackTitle = ""
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else {
            throw AuthError.biometricsUnavailable
        }
        return try await context.evaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics, localizedReason: "Unlock your PantryTrack inventory."
        )
    }

    private func readCredential() throws -> Credential? {
        var query = credentialQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data,
              let credential = try? JSONDecoder().decode(Credential.self, from: data),
              credential.salt.count == 16, credential.verifier.count == 32 else {
            throw AuthError.credentialUnavailable
        }
        return credential
    }

    private func derive(_ password: String, salt: Data) throws -> Data {
        let passwordBytes = Data(password.utf8)
        var verifier = Data(count: 32)
        let result = verifier.withUnsafeMutableBytes { verifierBytes in
            salt.withUnsafeBytes { saltBytes in
                passwordBytes.withUnsafeBytes { secretBytes in
                    CCKeyDerivationPBKDF(
                        CCPBKDFAlgorithm(kCCPBKDF2),
                        secretBytes.bindMemory(to: Int8.self).baseAddress, secretBytes.count,
                        saltBytes.bindMemory(to: UInt8.self).baseAddress, saltBytes.count,
                        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 600_000,
                        verifierBytes.bindMemory(to: UInt8.self).baseAddress, verifierBytes.count
                    )
                }
            }
        }
        guard result == Int32(kCCSuccess) else { throw AuthError.credentialUnavailable }
        return verifier
    }
}

enum AuthError: LocalizedError {
    case credentialUnavailable
    case incorrectPassword
    case biometricsUnavailable

    var errorDescription: String? {
        switch self {
        case .credentialUnavailable: return "PantryTrack couldn't access its login credential. Try again."
        case .incorrectPassword: return "That password is incorrect."
        case .biometricsUnavailable: return "Biometric unlock is unavailable. Enter your PantryTrack password."
        }
    }
}
