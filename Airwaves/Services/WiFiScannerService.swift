import CoreWLAN
import Foundation
import Observation

@Observable @MainActor
final class WiFiScannerService {
    private(set) var tracked: [String: TrackedNetwork] = [:]
    /// IDs the user unchecked in the table's "Show" column.
    private(set) var hiddenFromGraphs: Set<String> = []
    private(set) var isScanning = false
    private(set) var errorMessage: String?
    private(set) var lastScanDate: Date?
    var isPaused = false

    struct Record: Codable {
        let date: Date
        let networks: [ScannedNetwork]
    }
    private static let file = "wifi-scans.json"
    static let retention: TimeInterval = 15 * 60
    /// Newest first.
    private var saved: [Record]
    private var lastSave = Date.distantPast

    /// Keeps records newer than the retention window.
    static func recent(_ records: [Record], now: Date) -> [Record] {
        records.filter { now.timeIntervalSince($0.date) <= retention }
    }

    init() {
        saved = Self.recent(ResultStore.load(Self.file), now: .now)
        // Replay oldest to newest through the live merge path so the list and signal history come back.
        for record in saved.reversed() { apply(record.networks, at: record.date) }
    }

    private func apply(_ networks: [ScannedNetwork], at date: Date) {
        tracked = TrackedNetwork.merge(tracked, scan: networks, now: date, policy: WiFiSettings.currentPolicy())
        lastScanDate = date
    }

    var trackedNetworks: [TrackedNetwork] { Array(tracked.values) }

    func isShownInGraphs(_ id: String) -> Bool { !hiddenFromGraphs.contains(id) }

    func setShownInGraphs(_ id: String, _ shown: Bool) {
        if shown { hiddenFromGraphs.remove(id) } else { hiddenFromGraphs.insert(id) }
    }

    func scan() async {
        guard !isScanning else { return }
        isScanning = true
        errorMessage = nil
        defer { isScanning = false }

        do {
            // CoreWLAN types are not Sendable: create and use them inside the closure, return only value types.
            let networks = try await Task.detached(priority: .userInitiated) { () throws -> [ScannedNetwork] in
                guard let interface = CWWiFiClient.shared().interface() else {
                    throw NSError(domain: "WiFiScanner", code: 1, userInfo: [NSLocalizedDescriptionKey: "No Wi-Fi interface found."])
                }
                let raw = try interface.scanForNetworks(withName: nil, includeHidden: true)
                let scanned = ScannedNetwork.assigningUniqueIDs(raw.compactMap(ScannedNetwork.init(network:)))
                let connection = ScannedNetwork.Connection(
                    ssid: interface.ssid(),
                    bssid: interface.bssid(),
                    channelNumber: interface.wlanChannel()?.channelNumber
                )
                return ScannedNetwork.markingConnected(scanned, to: connection)
            }.value
            let now = Date.now
            apply(networks, at: now)
            saved = Self.recent([Record(date: now, networks: networks)] + saved, now: now)
            // The file is several hundred KB, so write it at most once a minute.
            if now.timeIntervalSince(lastSave) >= 60 {
                ResultStore.save(saved, to: Self.file)
                lastSave = now
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
