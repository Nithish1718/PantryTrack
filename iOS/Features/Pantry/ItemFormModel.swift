import Foundation

struct ItemPayload: Encodable {
    let id: UUID
    let name: String
    let category: FoodCategory
    let location: StorageLocation
    let quantity: Int
    let expiryDate: ExpiryDate
    let notes: String
    let revision: Int?
}

struct ItemFormModel {
    private let id: UUID
    private let revision: Int?
    var name: String
    var category: FoodCategory
    var location: StorageLocation
    var quantity: Int
    var expiry: Date
    var notes: String

    var isEditing: Bool { revision != nil }

    init(item: PantryItem? = nil) {
        id = item?.id ?? UUID()
        revision = item?.revision
        name = item?.name ?? ""
        category = item?.category ?? .produce
        location = item?.location ?? .fridge
        quantity = item?.quantity ?? 1
        expiry = item?.expiryDate.date ?? Calendar.current.date(byAdding: .day, value: 7, to: .now) ?? .now
        notes = item?.notes ?? ""
    }

    func payload() throws -> ItemPayload {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...80).contains(name.unicodeScalars.count) else {
            throw APIError(status: 0, message: "Enter an item name of 1 to 80 characters.")
        }
        guard notes.unicodeScalars.count <= 500 else {
            throw APIError(status: 0, message: "Storage notes can contain up to 500 characters.")
        }
        return ItemPayload(
            id: id, name: name, category: category, location: location,
            quantity: quantity, expiryDate: ExpiryDate(expiry), notes: notes, revision: revision
        )
    }
}
