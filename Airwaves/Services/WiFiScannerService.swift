import CoreWLAN
import Foundation
import Observation

@Observable @MainActor
final class WiFiScannerService {
    private(set) var networks: [ScannedNetwork] = []
    private(set) var isScanning = false
    private(set) var errorMessage: String?
    private(set) var lastScanDate: Date?
    var isPaused = false

    func scan() async {
        guard !isScanning else { return }
        isScanning = true
        errorMessage = nil
        defer { isScanning = false }

        do {
            // CoreWLAN types are not Sendable: create and use them inside the closure, return only value types.
            networks = try await Task.detached(priority: .userInitiated) { () throws -> [ScannedNetwork] in
                guard let interface = CWWiFiClient.shared().interface() else {
                    throw NSError(domain: "WiFiScanner", code: 1, userInfo: [NSLocalizedDescriptionKey: "No Wi-Fi interface found."])
                }
                let raw = try interface.scanForNetworks(withName: nil, includeHidden: true)
                return ScannedNetwork.assigningUniqueIDs(raw.compactMap(ScannedNetwork.init(network:)))
            }.value
            lastScanDate = .now
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
