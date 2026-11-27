import Foundation

enum FoodCategory: String, CaseIterable, Codable, Identifiable {
    case produce = "Produce"
    case dairy = "Dairy & Eggs"
    case grains = "Grains & Pasta"
    case protein = "Meat & Protein"
    case pantryGoods = "Pantry Goods"
    case spices = "Spices"
    case beverages = "Beverages"
    case other = "Other"

    var id: Self { self }

    var symbol: String {
        switch self {
        case .produce: return "leaf.fill"
        case .dairy: return "cup.and.saucer.fill"
        case .grains: return "takeoutbag.and.cup.and.straw.fill"
        case .protein: return "fork.knife"
        case .pantryGoods: return "shippingbox.fill"
        case .spices: return "flame.fill"
        case .beverages: return "mug.fill"
        case .other: return "basket.fill"
        }
    }
}

enum StorageLocation: String, CaseIterable, Codable, Identifiable {
    case fridge = "Fridge"
    case freezer = "Freezer"
    case pantry = "Pantry"
    case cupboard = "Cupboard"
    case counter = "Counter"
    case other = "Other"

    var id: Self { self }
}

enum QuantityUnit: String, CaseIterable, Codable, Identifiable {
    case pieces
    case grams = "g"
    case kilograms = "kg"
    case millilitres = "mL"
    case litres = "L"
    case packs

    var id: Self { self }

    func label(for quantity: Decimal) -> String {
        if self == .pieces && quantity == 1 { return "piece" }
        if self == .packs && quantity == 1 { return "pack" }
        return rawValue
    }
}
