import Foundation

protocol PantryClient: Sendable {
    func authenticate(_ credentials: AccountCredentials, registering: Bool) async throws -> AccountSession
    func items(_ token: String) async throws -> [PantryItem]
    func save(_ payload: ItemPayload, editing: Bool, token: String) async throws -> PantryItem
    func delete(_ item: PantryItem, token: String) async throws
    func logout(_ token: String) async throws
}
