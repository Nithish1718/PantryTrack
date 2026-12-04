import Foundation

private struct CheckFailure: Error, CustomStringConvertible {
    let description: String
}

@main
struct ClientCheck {
    static func main() async throws {
        let endpoint = try ServerEndpoint(CommandLine.arguments[1])
        let client = APIClient(endpoint: endpoint)
        let credentials = AccountCredentials(email: "check-\(UUID())@example.test", password: "check-password!")
        let session = try await client.authenticate(credentials, registering: true)
        let second = try await client.authenticate(credentials, registering: false)
        let now = Date.now
        let current = ExpiryDate(now)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now)!
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now)!
        let inThreeDays = Calendar.current.date(byAdding: .day, value: 3, to: now)!
        let inFourDays = Calendar.current.date(byAdding: .day, value: 4, to: now)!
        try expect(current.freshness(on: now) == .expiringSoon, "Items due today should be expiring soon.")
        try expect(ExpiryDate(yesterday).freshness(on: now) == .expired, "Yesterday should be expired.")
        try expect(ExpiryDate(inThreeDays).freshness(on: now) == .expiringSoon, "Include the third day.")
        try expect(ExpiryDate(inFourDays).freshness(on: now) == .fresh, "The fourth day should be fresh.")
        let encoded = try JSONEncoder().encode(current)
        let decoded = try JSONDecoder().decode(ExpiryDate.self, from: encoded)
        try expect(decoded == current, "A calendar date should round-trip unchanged.")
        try expect((try? ServerEndpoint("http://example.test")) == nil, "Remote HTTP must be rejected.")

        var form = ItemFormModel()
        form.name = "  Crème fraîche  "
        form.category = .dairy
        form.location = .fridge
        form.expiry = tomorrow
        let created = try await client.save(form.payload(), editing: false, token: session.token)
        try expect(created.name == "Crème fraîche", "The name should trim whitespace.")
        let synced = try await client.items(second.token)
        try expect(synced == [created], "Another session should see the stocked grocery.")

        let filter = PantryFilter(search: "creme", category: .dairy, location: .fridge, scope: .expiring)
        try expect(filter.apply(to: synced, now: now) == [created], "Search and filters should combine.")
        let originalSummary = DashboardSummary(items: synced, now: now)
        try expect(originalSummary.expiring == 1 && originalSummary.recent == [created], "Dashboard counts should match.")

        var edit = ItemFormModel(item: created)
        edit.quantity = 0
        edit.location = .freezer
        let changed = try await client.save(edit.payload(), editing: true, token: second.token)
        try expect(changed.quantity == 0 && changed.location == .freezer, "Edited values should persist.")
        let summary = DashboardSummary(items: [changed], now: now)
        try expect(summary.outOfStock == 1 && summary.expiring == 0, "Stock and freshness totals should stay separate.")

        try await client.delete(changed, token: session.token)
        let remaining = try await client.items(second.token)
        try expect(remaining.isEmpty, "Deleting on one device should update the other.")
        try await client.logout(session.token)
        try await client.logout(second.token)
        try checkRecentLimit(at: now)
        try await checkLocalStorage()
        print("Swift client, dashboard limit, expiry, filters, two-session sync, and offline storage passed.")
    }

    private static func checkRecentLimit(at now: Date) throws {
        let groceries = (0..<5).map { index in
            PantryItem(
                id: UUID(), name: "Item \(index)", category: .dairy, location: .fridge,
                quantity: 1, expiryDate: ExpiryDate(now), notes: "",
                createdAt: now.addingTimeInterval(Double(index)), revision: 1
            )
        }
        let summary = DashboardSummary(items: groceries, now: now)
        try expect(summary.total == 5, "The dashboard should count all groceries.")
        try expect(summary.recent.map(\.name) == ["Item 4", "Item 3", "Item 2"], "Show only the three newest groceries.")
    }

    private static func checkLocalStorage() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("pantry.json")
        // Use deterministic test functions so this Swift check can also run outside Apple platforms.
        let passwordHash: LocalPantryClient.PasswordHash = { Data($0.utf8) + $1 }
        let tokenHash: LocalPantryClient.TokenHash = { Data($0.utf8.reversed()) }
        let client = LocalPantryClient(file: file, passwordHash: passwordHash, tokenHash: tokenHash)
        let owner = AccountCredentials(email: "owner@example.test", password: "local-password")
        let session = try await client.authenticate(owner, registering: true)

        var form = ItemFormModel()
        form.name = "Oats"
        form.quantity = 1
        let item = try await client.save(form.payload(), editing: false, token: session.token)
        let duplicate = try await client.save(form.payload(), editing: false, token: session.token)
        try expect(duplicate == item, "An offline retry should not create a second item.")

        let reopened = LocalPantryClient(file: file, passwordHash: passwordHash, tokenHash: tokenHash)
        let retained = try await reopened.items(session.token)
        try expect(retained == [item], "The pantry and login should survive reopening local storage.")

        let other = AccountCredentials(email: "other@example.test", password: "local-password")
        let otherSession = try await reopened.authenticate(other, registering: true)
        let otherItems = try await reopened.items(otherSession.token)
        try expect(otherItems.isEmpty, "Device accounts must have separate inventories.")

        var edit = ItemFormModel(item: item)
        edit.quantity = 0
        let edited = try await reopened.save(edit.payload(), editing: true, token: session.token)
        try expect(edited.quantity == 0 && edited.revision == item.revision + 1, "Offline quantity updates must persist.")
        try await reopened.delete(edited, token: session.token)
        let remaining = try await reopened.items(session.token)
        try expect(remaining.isEmpty, "Deletion should update the offline pantry.")

        try await reopened.logout(session.token)
        do {
            _ = try await reopened.items(session.token)
            throw CheckFailure(description: "A signed-out device session should be rejected.")
        } catch let error as APIError where error.status == 401 {
            // Expected.
        }
        do {
            let wrong = AccountCredentials(email: owner.email, password: "wrong-password")
            _ = try await reopened.authenticate(wrong, registering: false)
            throw CheckFailure(description: "An incorrect offline password should be rejected.")
        } catch let error as APIError where error.status == 401 {
            // Expected.
        }
        let signedIn = try await reopened.authenticate(owner, registering: false)
        try expect(signedIn.email == owner.email, "The device account should remain available after sign-out.")
    }

    private static func expect(_ condition: @autoclosure () -> Bool, _ description: String) throws {
        if !condition() {
            throw CheckFailure(description: description)
        }
    }
}
