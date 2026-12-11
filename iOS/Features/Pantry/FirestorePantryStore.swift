import FirebaseAuth
import FirebaseFirestore
import Foundation

@MainActor
struct FirestorePantryStore: PantryStore {
    private let database = Firestore.firestore()

    func items(for session: AccountSession) async throws -> [PantryItem] {
        try await perform(for: session) { collection in
            let snapshots = try await collection.order(by: "createdAt", descending: true).getDocuments(source: .server)
            return try snapshots.documents.map(Self.item)
        }
    }

    func save(_ payload: ItemPayload, editing: Bool, for session: AccountSession) async throws -> PantryItem {
        try await perform(for: session) { collection in
            let reference = collection.document(payload.id.uuidString.lowercased())
            _ = try await database.runTransaction { transaction, errorPointer in
                do {
                    let snapshot = try transaction.getDocument(reference)
                    if editing {
                        guard snapshot.exists else { throw Self.itemMissing }
                        let previous = try snapshot.data(as: PantryRecord.self)
                        guard let revision = payload.revision, revision > 0, revision < Int.max else {
                            throw APIError(status: 400, message: "Reopen this grocery before editing it.")
                        }
                        let record = PantryRecord(payload, revision: revision + 1)
                        if previous.revision != revision {
                            if previous == record { return nil }
                            throw APIError(status: 409, message: "This item changed. Reopen it and try again.")
                        }
                        transaction.updateData(try Firestore.Encoder().encode(record), forDocument: reference)
                    } else if !snapshot.exists {
                        var data = try Firestore.Encoder().encode(PantryRecord(payload, revision: 1))
                        data["createdAt"] = FieldValue.serverTimestamp()
                        transaction.setData(data, forDocument: reference)
                    }
                    return nil
                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }
            }
            let saved = try await reference.getDocument(source: .server)
            guard saved.exists else { throw Self.itemMissing }
            return try Self.item(saved)
        }
    }

    func delete(_ item: PantryItem, for session: AccountSession) async throws {
        try await perform(for: session) { collection in
            try await collection.document(item.id.uuidString.lowercased()).delete()
        }
    }

    private func perform<Value>(
        for session: AccountSession, _ operation: (CollectionReference) async throws -> Value
    ) async throws -> Value {
        guard Auth.auth().currentUser?.uid == session.uid else {
            throw APIError(status: 401, message: "Your session has ended. Sign in again.")
        }
        let collection = database.collection("users").document(session.uid).collection("items")
        do {
            return try await operation(collection)
        } catch {
            let failure = error as NSError
            if failure.domain == APIError.errorDomain {
                throw APIError(status: failure.code, message: failure.localizedDescription)
            }
            if failure.domain == FirestoreErrorDomain {
                switch FirestoreErrorCode.Code(rawValue: failure.code) {
                case .unauthenticated:
                    throw APIError(status: 401, message: "Your session has ended. Sign in again.")
                case .permissionDenied:
                    throw APIError(status: 403, message: "Larder can’t access this pantry. Check the Firestore rules for this project.")
                case .unavailable:
                    throw APIError(status: 0, message: "Couldn’t reach the pantry. Check your internet connection and try again.")
                default:
                    break
                }
            }
            throw error
        }
    }

    nonisolated private static var itemMissing: APIError {
        APIError(status: 404, message: "This item is no longer in your pantry.")
    }

    private static func item(_ snapshot: DocumentSnapshot) throws -> PantryItem {
        guard let id = UUID(uuidString: snapshot.documentID),
              let createdAt = snapshot.get("createdAt") as? Timestamp else {
            throw APIError(status: 0, message: "A pantry record has an invalid identifier or creation time.")
        }
        let record = try snapshot.data(as: PantryRecord.self)
        return record.item(id: id, createdAt: createdAt.dateValue())
    }
}
