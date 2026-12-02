import Foundation

struct DashboardSummary {
    let total: Int
    let expiring: Int
    let expired: Int
    let outOfStock: Int
    let recent: [PantryItem]

    init(items: [PantryItem], now: Date) {
        total = items.count
        expiring = items.filter { PantryScope.expiring.includes($0, now: now) }.count
        expired = items.filter { PantryScope.expired.includes($0, now: now) }.count
        outOfStock = items.filter { PantryScope.outOfStock.includes($0, now: now) }.count
        recent = Array(items.sorted {
            $0.createdAt == $1.createdAt
                ? $0.id.uuidString < $1.id.uuidString
                : $0.createdAt > $1.createdAt
        }.prefix(5))
    }
}
