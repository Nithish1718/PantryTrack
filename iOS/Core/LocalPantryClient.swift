import Foundation

actor LocalPantryClient: PantryClient {
    typealias PasswordHash = @Sendable (String, Data) throws -> Data
    typealias TokenHash = @Sendable (String) -> Data

    private struct Credentials: Codable {
        let salt: Data
        let passwordHash: Data
    }

    private struct Session: Codable {
        let email: String
        let expiry: Date
    }

    private struct Pantry: Codable {
        var accounts: [String: Credentials] = [:]
        var sessions: [String: Session] = [:]
        var inventory: [String: [PantryItem]] = [:]
    }

    private let file: URL
    private let passwordHash: PasswordHash
    private let tokenHash: TokenHash

    init(file: URL, passwordHash: @escaping PasswordHash, tokenHash: @escaping TokenHash) {
        self.file = file
        self.passwordHash = passwordHash
        self.tokenHash = tokenHash
    }

    func authenticate(_ credentials: AccountCredentials, registering: Bool) throws -> AccountSession {
        let email = credentials.email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard email.unicodeScalars.count <= 254,
              email.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) != nil,
              (8...128).contains(credentials.password.unicodeScalars.count) else {
            throw APIError(status: 400, message: "Enter a valid email and a password of 8 to 128 characters.")
        }

        var pantry = try read()
        if registering {
            guard pantry.accounts[email] == nil else {
                throw APIError(status: 409, message: "An account already uses that email on this device.")
            }
            let salt = Data((0..<16).map { _ in UInt8.random(in: .min ... .max) })
            pantry.accounts[email] = Credentials(salt: salt, passwordHash: try passwordHash(credentials.password, salt))
        } else {
            guard let account = pantry.accounts[email] else { throw invalidLogin }
            let entered = try passwordHash(credentials.password, account.salt)
            let mismatch = zip(account.passwordHash, entered).reduce(UInt8(0)) { $0 | ($1.0 ^ $1.1) }
            guard entered.count == account.passwordHash.count, mismatch == 0 else { throw invalidLogin }
        }

        let now = Date.now
        let token = UUID().uuidString + UUID().uuidString
        pantry.sessions = pantry.sessions.filter { $0.value.expiry > now }
        pantry.sessions[key(for: token)] = Session(email: email, expiry: now.addingTimeInterval(30 * 24 * 3600))
        try write(pantry)
        return AccountSession(email: email, token: token)
    }

    func items(_ token: String) throws -> [PantryItem] {
        let pantry = try read()
        let account = try account(for: token, in: pantry)
        return pantry.inventory[account] ?? []
    }

    func save(_ payload: ItemPayload, editing: Bool, token: String) throws -> PantryItem {
        var pantry = try read()
        let account = try account(for: token, in: pantry)
        var items = pantry.inventory[account] ?? []
        let index = items.firstIndex { $0.id == payload.id }
        let existing = index.map { items[$0] }
        if editing {
            guard let existing else {
                throw APIError(status: 404, message: "This item is no longer in your pantry.")
            }
            guard existing.revision == payload.revision else {
                if let revision = payload.revision, existing.revision - 1 == revision,
                   existing.name == payload.name, existing.category == payload.category,
                   existing.location == payload.location, existing.quantity == payload.quantity,
                   existing.expiryDate == payload.expiryDate, existing.notes == payload.notes {
                    return existing
                }
                throw APIError(status: 409, message: "This item changed. Reopen it and try again.")
            }
        } else if let existing {
            return existing
        }

        let saved = PantryItem(
            id: payload.id, name: payload.name, category: payload.category, location: payload.location,
            quantity: payload.quantity, expiryDate: payload.expiryDate, notes: payload.notes,
            createdAt: existing?.createdAt ?? .now, revision: (existing?.revision ?? 0) + 1
        )
        if let index {
            items[index] = saved
        } else {
            items.insert(saved, at: 0)
        }
        pantry.inventory[account] = items
        try write(pantry)
        return saved
    }

    func delete(_ item: PantryItem, token: String) throws {
        var pantry = try read()
        let account = try account(for: token, in: pantry)
        pantry.inventory[account]?.removeAll { $0.id == item.id }
        try write(pantry)
    }

    func logout(_ token: String) throws {
        var pantry = try read()
        pantry.sessions.removeValue(forKey: key(for: token))
        try write(pantry)
    }

    private var invalidLogin: APIError {
        APIError(status: 401, message: "The email or password is incorrect for this device.")
    }

    private func account(for token: String, in pantry: Pantry) throws -> String {
        guard let session = pantry.sessions[key(for: token)], session.expiry > .now else {
            throw APIError(status: 401, message: "Your session has ended. Sign in again.")
        }
        return session.email
    }

    private func key(for token: String) -> String {
        tokenHash(token).base64EncodedString()
    }

    private func read() throws -> Pantry {
        do {
            return try JSONDecoder().decode(Pantry.self, from: Data(contentsOf: file))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return Pantry()
        }
    }

    private func write(_ pantry: Pantry) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(pantry)
        #if os(iOS)
        try data.write(to: file, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: file, options: .atomic)
        #endif
    }
}
