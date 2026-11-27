import Foundation
import Observation

@MainActor
@Observable
final class PantryViewModel {
    private(set) var items: [PantryItem] = []
    private(set) var hasLoaded = false
    private(set) var loadError: String?
    private let storage = StorageService()

    func load() {
        guard !hasLoaded else { return }
        do {
            items = try storage.load()
            loadError = nil
            hasLoaded = true
        } catch {
            loadError = "PantryTrack couldn’t read your saved inventory. Try opening it again."
        }
    }

    func item(withID id: PantryItem.ID) -> PantryItem? {
        items.first { $0.id == id }
    }

    func save(_ draft: ItemDraft, editing id: PantryItem.ID?) throws {
        var updated = items
        if let id {
            guard let index = updated.firstIndex(where: { $0.id == id }) else {
                throw InventoryError.missingItem
            }
            updated[index] = try draft.item(replacing: updated[index])
        } else {
            updated.append(try draft.item())
        }
        try commit(updated)
    }

    func delete(_ id: PantryItem.ID) throws {
        try commit(items.filter { $0.id != id })
    }

    func addExamples() throws {
        guard items.isEmpty else { return }
        try commit(PantryItem.examples())
    }

    private func commit(_ updated: [PantryItem]) throws {
        guard hasLoaded else { throw InventoryError.unavailable }
        do {
            try storage.save(updated)
            items = updated
        } catch {
            throw InventoryError.unavailable
        }
    }
}

enum InventoryError: LocalizedError {
    case unavailable
    case missingItem

    var errorDescription: String? {
        switch self {
        case .unavailable: return "PantryTrack couldn’t save your changes. Please try again."
        case .missingItem: return "This item is no longer in your pantry."
        }
    }
}
