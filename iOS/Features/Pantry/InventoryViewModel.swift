import Foundation
import Observation

@MainActor
@Observable
final class InventoryViewModel {
    private let client: any PantryClient
    private let session: AccountSession
    private let onSessionExpired: () -> Void
    private var loadGeneration = 0
    private(set) var items: [PantryItem] = []
    private(set) var hasLoaded = false
    private(set) var isLoading = false
    private(set) var isSaving = false
    var loadError: String?
    var filter = PantryFilter()

    init(client: any PantryClient, session: AccountSession, onSessionExpired: @escaping () -> Void) {
        self.client = client
        self.session = session
        self.onSessionExpired = onSessionExpired
    }

    func selectScope(_ scope: PantryScope) {
        filter = PantryFilter(scope: scope)
    }

    func refresh() async {
        guard !isLoading, !isSaving else { return }
        loadGeneration += 1
        let generation = loadGeneration
        isLoading = true
        loadError = nil
        defer {
            if generation == loadGeneration { isLoading = false }
        }
        do {
            let fetched = try await client.items(session.token)
            guard generation == loadGeneration, !Task.isCancelled else { return }
            items = fetched
            hasLoaded = true
        } catch {
            guard generation == loadGeneration, !Task.isCancelled else { return }
            handleSessionError(error)
            loadError = error.localizedDescription
        }
    }

    func save(_ form: ItemFormModel) async throws {
        try await save(form.payload(), editing: form.isEditing)
    }

    private func save(_ payload: ItemPayload, editing: Bool) async throws {
        try beginMutation()
        defer { isSaving = false }
        do {
            let saved = try await client.save(payload, editing: editing, token: session.token)
            if let index = items.firstIndex(where: { $0.id == saved.id }) {
                items[index] = saved
            } else {
                items.insert(saved, at: 0)
            }
        } catch {
            handleSessionError(error)
            throw error
        }
    }

    func adjustQuantity(_ item: PantryItem, by change: Int) async throws {
        let quantity = item.quantity + change
        guard (0...999).contains(quantity) else { return }
        let updated = ItemPayload(
            id: item.id, name: item.name, category: item.category, location: item.location,
            quantity: quantity, expiryDate: item.expiryDate, notes: item.notes, revision: item.revision
        )
        do {
            try await save(updated, editing: true)
        } catch let error as APIError where error.status == 409 {
            await refresh()
            throw APIError(status: 409, message: "The item changed. Check the updated quantity and try again.")
        } catch let error as APIError where error.status == 404 {
            await refresh()
            throw error
        }
    }

    func delete(_ item: PantryItem) async throws {
        try beginMutation()
        defer { isSaving = false }
        do {
            try await client.delete(item, token: session.token)
            items.removeAll { $0.id == item.id }
        } catch {
            handleSessionError(error)
            throw error
        }
    }

    private func beginMutation() throws {
        guard !isSaving else {
            throw APIError(status: 0, message: "A pantry change is already saving. Try again in a moment.")
        }
        loadGeneration += 1
        isLoading = false
        isSaving = true
    }

    private func handleSessionError(_ error: Error) {
        if let error = error as? APIError, error.status == 401 {
            onSessionExpired()
        }
    }
}
