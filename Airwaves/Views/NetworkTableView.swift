import SwiftUI

struct NetworkTableView: View {
    let networks: [ScannedNetwork]
    @Binding var sortOrder: [KeyPathComparator<ScannedNetwork>]
    @State private var selection: ScannedNetwork.ID?

    var body: some View {
        Table(networks, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("Network", value: \.ssid) { network in
                HStack(spacing: 8) {
                    Image(systemName: "cellularbars", variableValue: Double(Theme.signalBars(for: network.rssi)) / 4)
                        .foregroundStyle(Theme.signalColor(for: network.rssi))
                    Circle()
                        .fill(Theme.networkColor(for: network))
                        .frame(width: 8, height: 8)
                    Text(network.ssid)
                        .fontWeight(.medium)
                        .italic(network.isHidden)
                        .foregroundStyle(network.isHidden ? .secondary : .primary)
                }
                .cell()
            }
            .width(min: 180, ideal: 260)

            TableColumn("Band", value: \.band.rawValue) { network in
                Text(network.band.rawValue)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.bandColor(for: network.band))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.bandColor(for: network.band).opacity(0.13), in: Capsule())
                    .cell()
            }
            .width(75)

            TableColumn("Channel", value: \.channelNumber) { network in
                HStack(spacing: 0) {
                    Text("\(network.channelNumber)")
                    if network.centerChannel != network.channelNumber {
                        Text(" · ctr \(network.centerChannel)")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.system(size: 15, design: .monospaced))
                .monospacedDigit()
                .cell()
            }
            .width(min: 80, ideal: 110)

            TableColumn("Width", value: \.channelWidthMHz) { network in
                Text("\(network.channelWidthMHz) MHz")
                    .foregroundStyle(.secondary)
                    .cell()
            }
            .width(80)

            TableColumn("Signal", value: \.rssi) { network in
                let color = Theme.signalColor(for: network.rssi)
                HStack(spacing: 8) {
                    SignalMeter(rssi: network.rssi, color: color)
                    Text("\(network.rssi)")
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(color)
                        .frame(width: 36, alignment: .trailing)
                }
                .cell()
            }
            .width(min: 150, ideal: 170)

            TableColumn("Noise", value: \.noise) { network in
                Text(network.noise != 0 ? "\(network.noise) dBm" : "—")
                    .font(.system(size: 15, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .cell()
            }
            .width(85)

            TableColumn("Security", value: \.security) { network in
                let isOpen = network.security == "Open"
                Label(network.security, systemImage: isOpen ? "lock.open.fill" : "lock.fill")
                    .foregroundStyle(isOpen ? Theme.warning : Color.primary)
                    .cell()
            }
            .width(min: 90, ideal: 100)
        }
        .alternatingRowBackgrounds()
    }
}

private struct SignalMeter: View {
    let rssi: Int
    let color: Color
    private let width: CGFloat = 90

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Theme.border)
            Capsule().fill(color)
                .frame(width: width * min(max(Double(rssi + 100) / 80, 0), 1))
        }
        .frame(width: width, height: 6)
        .accessibilityHidden(true)
    }
}

private extension View {
    /// Shared cell look: 15pt type and enough padding for ~40pt rows.
    func cell() -> some View {
        font(.system(size: 15)).padding(.vertical, 9)
    }
}
