import Foundation
import XCTest
@testable import PantryTrackCore

final class PantryTrackCoreTests: XCTestCase {
    func testFreshnessBoundariesIncludeExpiryDay() {
        XCTAssertEqual(FreshnessStatus(daysRemaining: -1), .expired)
        XCTAssertEqual(FreshnessStatus(daysRemaining: 0), .expiringSoon)
        XCTAssertEqual(FreshnessStatus(daysRemaining: 3), .expiringSoon)
        XCTAssertEqual(FreshnessStatus(daysRemaining: 4), .fresh)
    }

    func testExpiryDateSurvivesTimeZoneChangesAndDaylightSaving() throws {
        let pacificZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let pacific = ExpiryDay.calendar(in: pacificZone)
        let utc = ExpiryDay.calendar(in: try XCTUnwrap(TimeZone(secondsFromGMT: 0)))
        let now = try XCTUnwrap(pacific.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 23)))
        let date = try XCTUnwrap(pacific.date(from: DateComponents(year: 2026, month: 3, day: 9)))
        let expiry = ExpiryDay(date, calendar: pacific)
        XCTAssertEqual(expiry.daysRemaining(from: now, calendar: pacific), 2)
        XCTAssertEqual(utc.component(.day, from: try XCTUnwrap(expiry.date(in: utc))), 9)
    }

    func testSearchAndFiltersCombineAndDashboardMatches() {
        let now = Date.now
        let items = PantryItem.examples(asOf: now)
        let query = PantryQuery(scope: .expiringSoon, category: .dairy, location: .fridge, search: "  MILK ")
        XCTAssertEqual(query.results(in: items, now: now).map(\.name), ["Milk"])
        XCTAssertEqual(DashboardViewModel(items: items, now: now).count(for: .expired), 1)

        var emptyMilk = items[0]
        emptyMilk.quantity = 0
        XCTAssertEqual(PantryQuery(scope: .outOfStock).results(in: [emptyMilk], now: now).count, 1)
        XCTAssertTrue(query.results(in: [emptyMilk], now: now).isEmpty)
    }

    func testDraftValidatesDecimalAndPreservesIdentity() throws {
        let existing = PantryItem.examples()[0]
        var draft = ItemDraft(item: existing)
        let locale = Locale(identifier: "de_DE")
        draft.quantity = "0,75"
        let edited = try draft.item(replacing: existing, locale: locale)
        XCTAssertEqual(edited.quantity, Decimal(75) / 100)
        XCTAssertEqual(edited.id, existing.id)
        XCTAssertEqual(edited.addedAt, existing.addedAt)

        for invalid in ["-1", "2,34g", "1,2345", "1,2,3", "1000000"] {
            draft.quantity = invalid
            XCTAssertThrowsError(try draft.item(locale: locale), "Accepted \(invalid)")
        }
        draft.name = "   "
        XCTAssertThrowsError(try draft.item(locale: locale))
    }

    func testStorageRoundTripAndCorruptData() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let url = directory.appendingPathComponent("pantry.json")
        let storage = StorageService(fileURL: url)
        defer { try? FileManager.default.removeItem(at: directory) }

        XCTAssertEqual(try storage.load(), [])
        let inventory = PantryItem.examples()
        try storage.save(inventory)
        XCTAssertEqual(try storage.load(), inventory)
        try storage.save([])
        XCTAssertEqual(try storage.load(), [])
        try Data("malformed".utf8).write(to: url)
        XCTAssertThrowsError(try storage.load())
    }
}
