import Foundation

/// Subset of `networkQuality -c` JSON. Every field is optional so a key missing on another macOS version never fails the decode.
struct NetworkQualityOutput: Codable, Sendable, Equatable {
    var dlThroughput: Double? // bits/s
    var ulThroughput: Double? // bits/s
    var responsiveness: Double? // RPM
    var baseRtt: Double? // ms
    var interfaceName: String?

    enum CodingKeys: String, CodingKey {
        case dlThroughput = "dl_throughput"
        case ulThroughput = "ul_throughput"
        case responsiveness
        case baseRtt = "base_rtt"
        case interfaceName = "interface_name"
    }
}

struct SpeedTestResult: Codable, Sendable, Equatable, Identifiable {
    var id = UUID()
    var date: Date
    var output: NetworkQualityOutput
}

enum SpeedTest {
    static func formatMbps(_ bitsPerSecond: Double?) -> String {
        bitsPerSecond.map { String(format: "%.1f", $0 / 1_000_000) } ?? "—"
    }

    static func formatNumber(_ value: Double?, decimals: Int = 0) -> String {
        value.map { String(format: "%.\(decimals)f", $0) } ?? "—"
    }

    /// nil when the output is empty, malformed, or carries no measurement (offline).
    static func parse(_ json: String) -> NetworkQualityOutput? {
        guard let output = try? JSONDecoder().decode(NetworkQualityOutput.self, from: Data(json.utf8)),
              output.dlThroughput != nil || output.ulThroughput != nil || output.responsiveness != nil
        else { return nil }
        return output
    }

    static func run() async -> NetworkQualityOutput? {
        guard let json = try? await Shell.run("/usr/bin/networkQuality", ["-c"]) else { return nil }
        return parse(json)
    }
}

enum SpeedTestHistory {
    static let limit = 20
    private static let key = "speedTestHistory"

    /// Newest first, capped at `limit`.
    static func trimmed(_ results: [SpeedTestResult]) -> [SpeedTestResult] {
        Array(results.sorted { $0.date > $1.date }.prefix(limit))
    }

    static func load(_ defaults: UserDefaults = .standard) -> [SpeedTestResult] {
        guard let data = defaults.data(forKey: key),
              let results = try? JSONDecoder().decode([SpeedTestResult].self, from: data) else { return [] }
        return trimmed(results)
    }

    static func save(_ results: [SpeedTestResult], to defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(trimmed(results)), forKey: key)
    }
}
