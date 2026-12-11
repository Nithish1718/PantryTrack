import Foundation

struct AccountSession: Codable, Equatable {
    let uid: String
    let email: String
}

struct AccountCredentials: Encodable {
    let email: String
    let password: String
}

struct APIError: LocalizedError, CustomNSError {
    static let errorDomain = "org.larder.pantry.error"
    let status: Int
    let message: String

    var errorDescription: String? { message }
    var errorCode: Int { status }
    var errorUserInfo: [String: Any] { [NSLocalizedDescriptionKey: message] }
}

@MainActor
protocol PantryStore {
    func items(for session: AccountSession) async throws -> [PantryItem]
    func save(_ payload: ItemPayload, editing: Bool, for session: AccountSession) async throws -> PantryItem
    func delete(_ item: PantryItem, for session: AccountSession) async throws
}
