import CommonCrypto
import CryptoKit
import Foundation

enum DevicePantry {
    static let client = LocalPantryClient(
        file: URL.applicationSupportDirectory.appendingPathComponent("Larder/pantry.json"),
        passwordHash: { password, salt in try derivePassword(password, salt: salt) },
        tokenHash: { Data(SHA256.hash(data: Data($0.utf8))) }
    )

    private static func derivePassword(_ password: String, salt: Data) throws -> Data {
        let passwordLength = password.utf8.count
        let saltBytes = Array(salt)
        var digest = [UInt8](repeating: 0, count: 32)
        let digestLength = digest.count
        let status = password.withCString { bytes in
            CCKeyDerivationPBKDF(
                CCPBKDFAlgorithm(kCCPBKDF2),
                bytes, passwordLength,
                saltBytes, saltBytes.count, CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 600_000,
                &digest, digestLength
            )
        }
        guard status == kCCSuccess else {
            throw APIError(status: 0, message: "Larder couldn’t protect this device account.")
        }
        return Data(digest)
    }
}
