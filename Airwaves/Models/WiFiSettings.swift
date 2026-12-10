import Foundation

/// UserDefaults keys and options for the Wi-Fi analyzer. Zero means "never" / "forever" where noted.
enum WiFiSettings {
    static let scanIntervalKey = "wifiScanInterval"
    static let removeInactiveKey = "wifiRemoveInactiveMinutes"
    static let historyKey = "wifiHistoryHours"

    static let defaultScanInterval = 10
    static let defaultRemoveInactiveMinutes = 60
    static let defaultHistoryHours = 12

    static let scanIntervals = [10, 30, 60]
    static let removeInactiveOptions = [0, 1, 5, 10, 30, 60]
    static let historyOptions = [12, 24, 0]

    /// @AppStorage only writes on change, so unset keys must fall back to the defaults here.
    static func currentPolicy(_ defaults: UserDefaults = .standard) -> HistoryPolicy {
        let remove = defaults.object(forKey: removeInactiveKey) as? Int ?? defaultRemoveInactiveMinutes
        let history = defaults.object(forKey: historyKey) as? Int ?? defaultHistoryHours
        return HistoryPolicy(
            removeInactiveAfter: remove > 0 ? TimeInterval(remove * 60) : nil,
            keepHistoryFor: history > 0 ? TimeInterval(history * 3600) : nil
        )
    }
}

struct HistoryPolicy: Sendable {
    var removeInactiveAfter: TimeInterval?
    var keepHistoryFor: TimeInterval?
}
