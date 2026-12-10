import AppKit
import CoreLocation
import Observation

@Observable @MainActor
final class LocationPermissionManager: NSObject, CLLocationManagerDelegate {
    private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined
    /// False until the delegate's first callback: at launch the manager briefly reports .notDetermined even when access was granted.
    private(set) var isStatusKnown = false

    @ObservationIgnored private let manager = CLLocationManager()

    var isAuthorized: Bool {
        authorizationStatus == .authorizedAlways
    }

    override init() {
        super.init()
        manager.delegate = self
        authorizationStatus = manager.authorizationStatus
    }

    func requestPermission() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices") {
                NSWorkspace.shared.open(url)
            }
        default:
            break
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorizationStatus = status
            self.isStatusKnown = true
        }
    }
}
