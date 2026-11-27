import Foundation

struct DashboardViewModel {
    let items: [PantryItem]
    let now: Date

    func count(for scope: PantryScope) -> Int {
        items.filter { scope.includes($0, now: now) }.count
    }

    var upcoming: [PantryItem] {
        let items = PantryQuery(scope: .expiringSoon).results(in: self.items, now: now)
        return Array(items.prefix(3))
    }

    var recent: [PantryItem] {
        Array(items.sorted { $0.addedAt > $1.addedAt }.prefix(4))
    }
}
