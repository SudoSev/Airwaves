import AppKit
import SwiftUI

extension WiFiHealth {
    var menuBarSymbol: String {
        switch tier {
        case .good: "wifi"
        case .fair, .weak: "wifi.exclamationmark"
        case nil: "wifi.slash"
        }
    }
}

struct MenuBarPanel: View {
    let health: WiFiHealth
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(health.headline).font(.system(size: 15, weight: .semibold))
            Text(health.sentence).font(.system(size: 13)).foregroundStyle(.secondary)
            if let network = health.connected?.network {
                Text("\(network.ssid)  \(network.rssi) dBm · \(SignalTier(rssi: network.rssi).label)")
                    .font(.system(size: 13, weight: .medium))
            }
            Divider()
            HStack {
                Button("Open Airwaves") {
                    dismiss()
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding(14)
        .frame(width: 300)
        .fixedSize(horizontal: false, vertical: true)
    }
}
