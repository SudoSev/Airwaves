import SwiftUI

struct NetworkTableView: View {
    let networks: [ScannedNetwork]
    @Binding var sortOrder: [KeyPathComparator<ScannedNetwork>]
    @State private var selection: ScannedNetwork.ID?

    var body: some View {
        Table(networks, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("SSID", value: \.ssid) { network in
                HStack(spacing: 6) {
                    Image(systemName: signalIcon(for: network.rssi))
                        .foregroundStyle(signalColor(for: network.rssi))
                        .frame(width: 16)
                    Text(network.ssid)
                        .foregroundStyle(network.isHidden ? .secondary : .primary)
                        .italic(network.isHidden)
                }
            }
            .width(min: 160, ideal: 240)

            TableColumn("Band", value: \.band.rawValue) { network in
                Text(network.band.rawValue)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(bandColor(for: network.band).opacity(0.15))
                    .foregroundStyle(bandColor(for: network.band))
                    .clipShape(Capsule())
            }
            .width(75)

            TableColumn("Channel", value: \.channelNumber) { network in
                Text("\(network.channelNumber)")
                    .monospacedDigit()
            }
            .width(70)

            TableColumn("Width", value: \.channelWidthMHz) { network in
                Text("\(network.channelWidthMHz) MHz")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .width(75)

            TableColumn("Signal (RSSI)", value: \.rssi) { network in
                Text("\(network.rssi) dBm")
                    .monospacedDigit()
                    .fontWeight(.medium)
                    .foregroundStyle(signalColor(for: network.rssi))
            }
            .width(95)

            TableColumn("Noise", value: \.noise) { network in
                Text(network.noise != 0 ? "\(network.noise) dBm" : "—")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .width(80)

            TableColumn("Security", value: \.security) { network in
                Text(network.security)
                    .foregroundStyle(network.security == "Open" ? .red : .primary)
            }
            .width(80)
        }
        .alternatingRowBackgrounds()
    }

    private func signalIcon(for rssi: Int) -> String {
        rssi >= -70 ? "wifi" : "wifi.exclamationmark"
    }

    private func signalColor(for rssi: Int) -> Color {
        switch rssi {
        case -60...0:     return .green
        case -75 ..< -60: return .orange
        default:          return .red
        }
    }

    private func bandColor(for band: Band) -> Color {
        switch band {
        case .ghz2_4: return .blue
        case .ghz5:   return .purple
        case .ghz6:   return .teal
        }
    }
}
