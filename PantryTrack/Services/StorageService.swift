import Foundation

struct StorageService {
    var fileURL: URL?

    private func inventoryURL() throws -> URL {
        if let fileURL { return fileURL }
        let support = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true
        )
        return support.appendingPathComponent("PantryTrack", isDirectory: true)
            .appendingPathComponent("pantry.json")
    }

    func load() throws -> [PantryItem] {
        let url = try inventoryURL()
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return []
        }
        return try JSONDecoder().decode([PantryItem].self, from: data)
    }

    func save(_ items: [PantryItem]) throws {
        let url = try inventoryURL()
        let data = try JSONEncoder().encode(items)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        #if os(iOS)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: url, options: .atomic)
        #endif
    }
}
