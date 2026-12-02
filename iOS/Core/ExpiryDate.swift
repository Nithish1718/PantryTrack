import Foundation

/// Stores a calendar date without a time so travel cannot change the recorded expiry.
struct ExpiryDate: Codable, Comparable {
    let year: Int
    let month: Int
    let day: Int

    private static var localCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }

    private static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .gmt
        return calendar
    }

    private func date(in calendar: Calendar) -> Date? {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    }

    init(_ date: Date) {
        let parts = Self.localCalendar.dateComponents([.year, .month, .day], from: date)
        year = parts.year ?? 2000
        month = parts.month ?? 1
        day = parts.day ?? 1
    }

    var date: Date {
        date(in: Self.localCalendar) ?? .now
    }

    var formatted: String {
        let calendar = Self.utcCalendar
        let format = Date.FormatStyle(date: .abbreviated, time: .omitted, calendar: calendar, timeZone: .gmt)
        return date(in: calendar)?.formatted(format) ?? ""
    }

    func daysLeft(from now: Date = .now) -> Int {
        let calendar = Self.utcCalendar
        // Use the device's local day for today and UTC for date arithmetic across DST.
        guard let today = Self(now).date(in: calendar), let expiry = date(in: calendar) else { return 0 }
        return calendar.dateComponents([.day], from: today, to: expiry).day ?? 0
    }

    func freshness(on now: Date = .now) -> Freshness {
        switch daysLeft(from: now) {
        case ..<0: .expired
        case 0...3: .expiringSoon
        default: .fresh
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)
        let parts = value.split(separator: "-", omittingEmptySubsequences: false)
        let calendar = Self.utcCalendar
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              (1...9999).contains(year),
              let date = calendar.date(from: DateComponents(year: year, month: month, day: day)),
              calendar.component(.year, from: date) == year,
              calendar.component(.month, from: date) == month,
              calendar.component(.day, from: date) == day else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid expiry date.")
        }
        self.year = year
        self.month = month
        self.day = day
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(String(format: "%04d-%02d-%02d", year, month, day))
    }
}
