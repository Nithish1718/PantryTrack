import Foundation

enum FoodCategory: String, CaseIterable, Codable, Identifiable {
    case dairy = "Dairy"
    case grains = "Grains"
    case produce = "Produce"
    case spices = "Spices"

    var id: Self { self }
    var thumbnail: String { "Category\(rawValue)" }
}

enum StorageLocation: String, CaseIterable, Codable, Identifiable {
    case fridge = "Fridge"
    case freezer = "Freezer"
    case pantry = "Pantry"

    var id: Self { self }

    var symbol: String {
        switch self {
        case .fridge: "refrigerator"
        case .freezer: "snowflake"
        case .pantry: "cabinet"
        }
    }
}

enum Freshness: String, CaseIterable, Identifiable {
    case fresh = "Fresh"
    case expiringSoon = "Expiring Soon"
    case expired = "Expired"

    var id: Self { self }
}

struct PantryItem: Codable, Identifiable, Equatable {
    let id: UUID
    let name: String
    let category: FoodCategory
    let location: StorageLocation
    let quantity: Int
    let expiryDate: ExpiryDate
    let notes: String
    let createdAt: Date
    let revision: Int

    var units: String { quantity == 1 ? "1 unit" : "\(quantity) units" }
}

struct InventoryResponse: Decodable {
    let items: [PantryItem]
}
