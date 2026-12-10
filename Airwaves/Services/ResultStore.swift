import Foundation

/// One JSON file per tool in Application Support, newest first. Errors are swallowed: a lost history must never block the app.
enum ResultStore {
    // Tests point this at a temporary directory.
    nonisolated(unsafe) static var directory = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent(Bundle.main.bundleIdentifier ?? "io.github.airwaves.Airwaves")

    static func load<T: Decodable>(_ file: String) -> [T] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: directory.appendingPathComponent(file)) else { return [] }
        return (try? decoder.decode([T].self, from: data)) ?? []
    }

    static func save<T: Encodable>(_ items: [T], to file: String) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? encoder.encode(items).write(to: directory.appendingPathComponent(file), options: .atomic)
    }
}
