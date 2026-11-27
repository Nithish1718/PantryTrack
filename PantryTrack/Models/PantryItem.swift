import Foundation

/// An expiry label describes a calendar day and stays the same when the device travels.
struct ExpiryDay: Codable, Comparable {
    let year: Int
    let month: Int
    let day: Int

    static func calendar(in timeZone: TimeZone = .current) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    init(_ date: Date, calendar: Calendar = Self.calendar()) {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        year = components.year ?? 1970
        month = components.month ?? 1
        day = components.day ?? 1
    }

    func date(in calendar: Calendar = Self.calendar()) -> Date? {
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: day)),
              Self(date, calendar: calendar) == self else { return nil }
        return date
    }

    func daysRemaining(from now: Date, calendar: Calendar = Self.calendar()) -> Int {
        guard let expiry = date(in: calendar) else { return 0 }
        return calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: expiry)
        ).day ?? 0
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

struct PantryItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var category: FoodCategory
    var quantity: Decimal
    var unit: QuantityUnit
    var location: StorageLocation
    var expiry: ExpiryDay
    var notes = ""
    var addedAt = Date()

    var isOutOfStock: Bool { quantity == 0 }

    var quantityDescription: String {
        "\(quantity.formatted(.number.precision(.fractionLength(0...3)))) \(unit.label(for: quantity))"
    }

    func freshness(on date: Date) -> FreshnessStatus {
        FreshnessStatus(daysRemaining: expiry.daysRemaining(from: date))
    }

    static func examples(asOf now: Date = .now) -> [PantryItem] {
        let calendar = ExpiryDay.calendar()

        func expiry(in days: Int) -> ExpiryDay {
            ExpiryDay(calendar.date(byAdding: .day, value: days, to: now) ?? now, calendar: calendar)
        }

        return [
            PantryItem(name: "Milk", category: .dairy, quantity: 1, unit: .litres,
                       location: .fridge, expiry: expiry(in: 1), addedAt: now),
            PantryItem(name: "Rice", category: .grains, quantity: 5, unit: .kilograms,
                       location: .pantry, expiry: expiry(in: 180), addedAt: now.addingTimeInterval(-60)),
            PantryItem(name: "Tomatoes", category: .produce, quantity: 500, unit: .grams,
                       location: .fridge, expiry: expiry(in: -1), addedAt: now.addingTimeInterval(-120)),
            PantryItem(name: "Eggs", category: .dairy, quantity: 6, unit: .pieces,
                       location: .fridge, expiry: expiry(in: 10), addedAt: now.addingTimeInterval(-180))
        ]
    }
}
