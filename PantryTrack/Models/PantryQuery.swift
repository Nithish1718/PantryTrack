import Foundation

enum PantryScope: String, CaseIterable, Identifiable {
    case all = "All items"
    case expiringSoon = "Expiring soon"
    case expired = "Expired"
    case outOfStock = "Out of stock"

    var id: Self { self }

    func includes(_ item: PantryItem, now: Date) -> Bool {
        switch self {
        case .all: return true
        case .expiringSoon: return !item.isOutOfStock && item.freshness(on: now) == .expiringSoon
        case .expired: return !item.isOutOfStock && item.freshness(on: now) == .expired
        case .outOfStock: return item.isOutOfStock
        }
    }
}

struct PantryQuery {
    var scope: PantryScope = .all
    var category: FoodCategory?
    var location: StorageLocation?
    var search = ""

    func results(in items: [PantryItem], now: Date) -> [PantryItem] {
        let term = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return items.filter { item in
            scope.includes(item, now: now)
                && (category == nil || item.category == category)
                && (location == nil || item.location == location)
                && (term.isEmpty || [item.name, item.category.rawValue, item.location.rawValue]
                    .contains { $0.localizedStandardContains(term) })
        }
        .sorted { lhs, rhs in
            if lhs.isOutOfStock != rhs.isOutOfStock { return !lhs.isOutOfStock }
            if lhs.expiry != rhs.expiry { return lhs.expiry < rhs.expiry }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }
}
