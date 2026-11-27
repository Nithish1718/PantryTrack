import Foundation

struct ItemDraft {
    var name = ""
    var category: FoodCategory = .produce
    var quantity = ""
    var unit: QuantityUnit = .pieces
    var location: StorageLocation = .fridge
    var expiry = Date()
    var notes = ""

    init(item: PantryItem? = nil) {
        guard let item else { return }
        name = item.name
        category = item.category
        quantity = item.quantity.formatted(.number.grouping(.never).precision(.fractionLength(0...3)))
        unit = item.unit
        location = item.location
        expiry = item.expiry.date() ?? .now
        notes = item.notes
    }

    func item(replacing existing: PantryItem? = nil, locale: Locale = .current) throws -> PantryItem {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { throw ValidationError.name }

        let cleanQuantity = quantity.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = cleanQuantity.components(separatedBy: locale.decimalSeparator ?? ".")
        let hasValidDigits = parts.allSatisfy { part in
            !part.isEmpty && part.allSatisfy { $0.wholeNumberValue.map { (0...9).contains($0) } ?? false }
        }
        guard parts.count <= 2, hasValidDigits, parts.count == 1 || parts[1].count <= 3 else {
            throw ValidationError.quantity
        }

        let normalized = parts.map { part in
            part.compactMap(\.wholeNumberValue).map { String($0) }.joined()
        }.joined(separator: ".")
        guard let amount = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")),
              amount >= 0, amount <= 999_999 else {
            throw ValidationError.quantity
        }

        return PantryItem(
            id: existing?.id ?? UUID(), name: cleanName, category: category,
            quantity: amount, unit: unit, location: location, expiry: ExpiryDay(expiry),
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            addedAt: existing?.addedAt ?? .now
        )
    }
}

enum ValidationError: LocalizedError {
    case name
    case quantity

    var errorDescription: String? {
        switch self {
        case .name: return "Enter a name for this item."
        case .quantity: return "Enter a quantity from 0 to 999,999 with up to three decimal places."
        }
    }
}
