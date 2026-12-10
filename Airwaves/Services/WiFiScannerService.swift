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
            tracked = TrackedNetwork.merge(tracked, scan: networks, now: now, policy: WiFiSettings.currentPolicy())
            lastScanDate = now
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
