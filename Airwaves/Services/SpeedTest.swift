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

    /// Newest complete progress line, e.g. `Downlink: 399.691 Mbps, 978 RPM - Uplink: 22.051 Mbps, 1475 RPM`. Lines end in `\r`; the unfinished tail is ignored.
    static func latestLive(in output: String) -> (download: Double, upload: Double)? {
        let lines = output.split(omittingEmptySubsequences: false) { $0 == "\r" || $0 == "\n" }.dropLast()
        for line in lines.reversed() {
            if let m = line.firstMatch(of: #/Downlink: ([\d.]+) Mbps, \d+ RPM - Uplink: ([\d.]+) Mbps/#),
               let down = Double(m.1), let up = Double(m.2) {
                return (down, up)
            }
        }
        return nil
    }

    /// networkQuality only prints live progress to a terminal, so it runs under `script`; the final JSON goes to a temp file.
    static func run(progress: @escaping @MainActor @Sendable (_ download: Double, _ upload: Double) -> Void) async -> NetworkQualityOutput? {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("airwaves-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let ran = try? await Shell.run("/usr/bin/script", ["-q", "/dev/null", "/usr/bin/networkQuality", "-c\(file.path)"]) { output in
            guard let live = latestLive(in: output) else { return }
            Task { @MainActor in progress(live.download, live.upload) }
        }
        guard ran != nil, let json = try? String(contentsOf: file, encoding: .utf8) else { return nil }
        return parse(json)
    }
}

enum SpeedTestHistory {
    static let limit = 20
    private static let file = "speed-tests.json"
    private static let legacyKey = "speedTestHistory"

    /// Newest first, capped at `limit`.
    static func trimmed(_ results: [SpeedTestResult]) -> [SpeedTestResult] {
        Array(results.sorted { $0.date > $1.date }.prefix(limit))
    }

    static func load(_ defaults: UserDefaults = .standard) -> [SpeedTestResult] {
        // One-time move from the old UserDefaults storage.
        if let data = defaults.data(forKey: legacyKey) {
            if let old = try? JSONDecoder().decode([SpeedTestResult].self, from: data) { save(old) }
            defaults.removeObject(forKey: legacyKey)
        }
        return trimmed(ResultStore.load(file))
    }

    static func save(_ results: [SpeedTestResult]) {
        ResultStore.save(trimmed(results), to: file)
    }
}
