import Foundation

enum PantryScope: String, CaseIterable, Identifiable {
    case all = "All items"
    case expiring = "Expiring soon"
    case expired = "Expired"
    case outOfStock = "Out of stock"

    var id: Self { self }

    func includes(_ item: PantryItem, now: Date) -> Bool {
        switch self {
        case .all: true
        case .expiring: item.quantity > 0 && item.expiryDate.freshness(on: now) == .expiringSoon
        case .expired: item.quantity > 0 && item.expiryDate.freshness(on: now) == .expired
        case .outOfStock: item.quantity == 0
        }
    }
}

struct PantryFilter {
    var search = ""
    var category: FoodCategory?
    var location: StorageLocation?
    var scope = PantryScope.all

    var isActive: Bool {
        !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        category != nil || location != nil || scope != .all
    }

    func apply(to items: [PantryItem], now: Date) -> [PantryItem] {
        let term = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return items.filter { item in
            (term.isEmpty || item.name.localizedStandardContains(term)) &&
            (category == nil || item.category == category) &&
            (location == nil || item.location == location) &&
            scope.includes(item, now: now)
        }
        .sorted {
            if $0.expiryDate != $1.expiryDate { return $0.expiryDate < $1.expiryDate }
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id.uuidString < $1.id.uuidString : order == .orderedAscending
        }
    }
}
