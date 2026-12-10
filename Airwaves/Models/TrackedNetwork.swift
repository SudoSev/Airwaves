import Foundation

struct SignalSample: Hashable, Sendable {
    let date: Date
    let rssi: Int
    let noise: Int
}

/// A network seen at least once this session, with its signal history.
struct TrackedNetwork: Identifiable, Hashable, Sendable {
    var network: ScannedNetwork
    var samples: [SignalSample]
    let firstSeen: Date
    var lastSeen: Date
    var isActive: Bool

    var id: String { network.id }

    /// Band (nil = all) and search filtering used by the Wi-Fi table.
    static func filter(_ networks: [TrackedNetwork], band: Band?, search: String) -> [TrackedNetwork] {
        networks.filter { (band == nil || $0.network.band == band) && $0.network.matches(search: search) }
    }

    // Samples can all be pruned for an inactive network; fall back to its last snapshot.
    var avgRSSI: Int {
        guard !samples.isEmpty else { return network.rssi }
        return Int((Double(samples.reduce(0) { $0 + $1.rssi }) / Double(samples.count)).rounded())
    }
    var minRSSI: Int { samples.map(\.rssi).min() ?? network.rssi }
    var maxRSSI: Int { samples.map(\.rssi).max() ?? network.rssi }

    /// Applies one scan: updates seen networks, marks the rest inactive, then prunes by `policy`.
    static func merge(
        _ previous: [String: TrackedNetwork],
        scan: [ScannedNetwork],
        now: Date,
        policy: HistoryPolicy
    ) -> [String: TrackedNetwork] {
        var result = previous
        for key in result.keys { result[key]?.isActive = false }

        for network in scan {
            let sample = SignalSample(date: now, rssi: network.rssi, noise: network.noise)
            if var existing = result[network.id] {
                existing.network = network
                existing.samples.append(sample)
                existing.lastSeen = now
                existing.isActive = true
                result[network.id] = existing
            } else {
                result[network.id] = TrackedNetwork(
                    network: network, samples: [sample], firstSeen: now, lastSeen: now, isActive: true
                )
            }
        }

        if let keep = policy.keepHistoryFor {
            let cutoff = now.addingTimeInterval(-keep)
            for key in result.keys { result[key]?.samples.removeAll { $0.date < cutoff } }
        }
        if let remove = policy.removeInactiveAfter {
            result = result.filter { $0.value.isActive || now.timeIntervalSince($0.value.lastSeen) <= remove }
        }
        return result
    }

    /// Label/value pairs shared by the details sheet and "Copy Details".
    var detailFields: [(label: String, value: String)] {
        let n = network
        return [
            ("Network", n.ssid),
            ("BSSID", n.bssidText),
            ("Band", n.band.rawValue),
            ("Channel", "\(n.channelNumber)"),
            ("Width", "\(n.channelWidthMHz) MHz"),
            ("Frequency", "\(n.frequencyMHz) MHz"),
            ("Mode", n.modeText),
            ("Security", n.security),
            ("Signal", "\(n.rssi) dBm (\(n.signalPercent)%)"),
            ("Average", "\(avgRSSI) dBm"),
            ("Min / Max", "\(minRSSI) / \(maxRSSI) dBm"),
            ("Noise", n.noise != 0 ? "\(n.noise) dBm" : "—"),
            ("SNR", n.snr.map { "\($0) dB" } ?? "—"),
            ("Connected", n.isConnected ? "Yes" : "No"),
            ("Status", isActive ? "Active" : "Inactive"),
            ("First seen", firstSeen.formatted(date: .abbreviated, time: .standard)),
            ("Last seen", lastSeen.formatted(date: .abbreviated, time: .standard)),
        ]
    }

    var detailsText: String {
        detailFields.map { "\($0.label): \($0.value)" }.joined(separator: "\n")
    }
}

enum WiFiCSV {
    /// RFC 4180: quote fields containing commas, quotes or line breaks; double embedded quotes.
    static func field(_ value: String) -> String {
        guard value.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    static func make(_ rows: [TrackedNetwork]) -> String {
        let header = [
            "SSID", "BSSID", "Band", "Channel", "Width (MHz)", "Frequency (MHz)", "Mode", "Security",
            "Signal (dBm)", "Signal (%)", "Noise (dBm)", "SNR (dB)", "Avg (dBm)", "Min (dBm)", "Max (dBm)",
            "Connected", "Active", "First seen", "Last seen",
        ]
        let iso = Date.ISO8601FormatStyle()
        let lines = rows.map { row -> [String] in
            let n = row.network
            return [
                n.ssid, n.bssid ?? "", n.band.rawValue, "\(n.channelNumber)", "\(n.channelWidthMHz)",
                "\(n.frequencyMHz)", n.generation ?? "", n.security,
                "\(n.rssi)", "\(n.signalPercent)", n.noise != 0 ? "\(n.noise)" : "", n.snr.map(String.init) ?? "",
                "\(row.avgRSSI)", "\(row.minRSSI)", "\(row.maxRSSI)",
                n.isConnected ? "true" : "false", row.isActive ? "true" : "false",
                row.firstSeen.formatted(iso), row.lastSeen.formatted(iso),
            ]
        }
        return ([header] + lines).map { $0.map(field).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }
}
