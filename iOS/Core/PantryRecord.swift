import Foundation

/// A Firestore document stores the item fields and a server-assigned creation time.
struct PantryRecord: Codable, Equatable {
    let name: String
    let category: FoodCategory
    let location: StorageLocation
    let quantity: Int
    let expiryDate: ExpiryDate
    let notes: String
    let revision: Int

    init(_ payload: ItemPayload, revision: Int) {
        name = payload.name
        category = payload.category
        location = payload.location
        quantity = payload.quantity
        expiryDate = payload.expiryDate
        notes = payload.notes
        self.revision = revision
    }

    func item(id: UUID, createdAt: Date) -> PantryItem {
        PantryItem(
            id: id, name: name, category: category, location: location, quantity: quantity,
            expiryDate: expiryDate, notes: notes, createdAt: createdAt, revision: revision
        )
    }
}
