import Foundation

private struct CheckFailure: Error, CustomStringConvertible {
    let description: String
}

@main
struct ClientCheck {
    static func main() async throws {
        let endpoint = try ServerEndpoint.configured(CommandLine.arguments[1], isSimulator: true)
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
        try checkBuildConfiguration()
        print("Swift client, server build configuration, dashboard limit, expiry, filters, and two-session sync passed.")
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

    private static func checkBuildConfiguration() throws {
        let simulator = try ServerEndpoint.configured(nil, isSimulator: true)
        try expect(simulator.url.absoluteString == ServerEndpoint.local, "The simulator should default to the local API.")
        let production = try ServerEndpoint.configured(" https://pantry.example.com/ ", isSimulator: false)
        try expect(production.url.absoluteString == "https://pantry.example.com", "iPhone builds should use their configured HTTPS API.")
        for invalid in [nil, "", "pantry.example.com", "http://pantry.example.com", ServerEndpoint.local,
                        "https://127.0.0.1:8765", "https://localhost", "https://[::1]"] {
            try expect((try? ServerEndpoint.configured(invalid, isSimulator: false)) == nil,
                       "An iPhone build should require a reachable HTTPS server address.")
        }
    }

    private static func expect(_ condition: @autoclosure () -> Bool, _ description: String) throws {
        if !condition() {
            throw CheckFailure(description: description)
        }
    }
}
