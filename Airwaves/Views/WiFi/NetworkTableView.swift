import AppKit
import SwiftUI

struct NetworkTableView: View {
    let scanner: WiFiScannerService
    let networks: [TrackedNetwork]
    let moreDetails: Bool
    @Binding var sortOrder: [KeyPathComparator<TrackedNetwork>]

    @State private var selection: TrackedNetwork.ID?
    @State private var detailsID: TrackedNetwork.ID?
    @SceneStorage("wifiTableColumnsV2") private var customization = TableColumnCustomization<TrackedNetwork>()

    var body: some View {
        // Two tables instead of hiding columns: TableColumnCustomization hid the wrong columns when many were hidden.
        Group {
            if moreDetails {
                Table(networks, selection: $selection, sortOrder: $sortOrder, columnCustomization: $customization) {
                    identityColumns
                    radioColumns
                    extraColumns
                }
            } else {
                Table(networks, selection: $selection, sortOrder: $sortOrder) { identityColumns }
            }
        }
        .alternatingRowBackgrounds()
        .contextMenu(forSelectionType: TrackedNetwork.ID.self) { ids in
            if let id = ids.first {
                Button("Show Details") { detailsID = id }
                Button("Copy Details") {
                    if let row = scanner.tracked[id] {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(row.detailsText, forType: .string)
                    }
                }
            }
        } primaryAction: { ids in
            detailsID = ids.first
        }
        .sheet(isPresented: Binding(get: { detailsID != nil }, set: { if !$0 { detailsID = nil } })) {
            if let id = detailsID, let row = scanner.tracked[id] {
                NetworkDetailsView(network: row)
            }
        }
    }

    @TableColumnBuilder<TrackedNetwork, KeyPathComparator<TrackedNetwork>>
    private var identityColumns: some TableColumnContent<TrackedNetwork, KeyPathComparator<TrackedNetwork>> {
        TableColumn("Show") { row in
            Toggle("Show in graphs", isOn: Binding(
                get: { scanner.isShownInGraphs(row.id) },
                set: { scanner.setShownInGraphs(row.id, $0) }
            ))
            .labelsHidden()
            .cell(row)
        }
        .width(40)
        .customizationID("show")

        TableColumn("Network", value: \.network.ssid) { row in
            let network = row.network
            HStack(spacing: 8) {
                Image(systemName: "cellularbars", variableValue: Double(Theme.signalBars(for: network.rssi)) / 4)
                    .foregroundStyle(Theme.signalColor(for: network.rssi))
                Circle()
                    .fill(Theme.networkColor(for: network))
                    .frame(width: 8, height: 8)
                if network.isConnected {
                    Image(systemName: "wifi")
                        .font(.system(size: 12))
                        .accessibilityLabel("Connected")
                }
                Text(network.ssid)
                    .fontWeight(network.isConnected ? .bold : .medium)
                    .italic(network.isHidden)
                    .selectableForeground(network.isHidden ? .secondary : .primary)
            }
            .cell(row)
        }
        .width(min: 180, ideal: 260)
        .customizationID("network")

        TableColumn("Signal", value: \.network.rssi) { row in
            SignalMeter(rssi: row.network.rssi, color: Theme.signalColor(for: row.network.rssi))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Signal \(row.network.rssi) dBm") // the bar is now the only signal readout
                .cell(row)
        }
        .width(min: 100, ideal: 120)
        .customizationID("signal")

        TableColumn("Avg", value: \.avgRSSI) { row in
            Text("\(row.avgRSSI) dBm \(SignalTier(rssi: row.avgRSSI).label)")
                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .selectableForeground(Theme.signalColor(for: row.avgRSSI))
                .cell(row)
        }
        .width(150)
        .customizationID("avg")

        TableColumn("Band", value: \.network.band.rawValue) { row in
            let band = row.network.band
            Text(band.rawValue)
                .font(.system(size: 12, weight: .semibold))
                .selectableForeground(Theme.bandColor(for: band))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Theme.bandColor(for: band).opacity(0.13), in: Capsule())
                .cell(row)
        }
        .width(75)
        .customizationID("band")

        TableColumn("Channel", value: \.network.channelNumber) { row in
            let network = row.network
            HStack(spacing: 0) {
                Text("\(network.channelNumber)")
                if network.centerChannel != network.channelNumber {
                    Text(" · ctr \(network.centerChannel)")
                        .font(.system(size: 12, design: .monospaced))
                        .selectableForeground(.secondary)
                }
            }
            .font(.system(size: 15, design: .monospaced))
            .monospacedDigit()
            .cell(row)
        }
        .width(min: 80, ideal: 110)
        .customizationID("channel")
    }

    @TableColumnBuilder<TrackedNetwork, KeyPathComparator<TrackedNetwork>>
    private var radioColumns: some TableColumnContent<TrackedNetwork, KeyPathComparator<TrackedNetwork>> {
        TableColumn("Graph") { row in
            Sparkline(samples: row.samples, color: Theme.networkColor(for: row.network))
                .frame(width: 60, height: 16)
                .cell(row)
        }
        .width(70)
        .customizationID("graph")

        TableColumn("Width", value: \.network.channelWidthMHz) { row in
            Text("\(row.network.channelWidthMHz) MHz")
                .selectableForeground(.secondary)
                .cell(row)
        }
        .width(80)
        .customizationID("width")

        TableColumn("Mode", value: \.network.modeText) { row in
            Text(row.network.modeText)
                .selectableForeground(.secondary)
                .cell(row)
        }
        .width(min: 100, ideal: 120)
        .customizationID("mode")

        TableColumn("Noise", value: \.network.noise) { row in
            let noise = row.network.noise
            Text(noise != 0 ? "\(noise) dBm" : "—")
                .font(.system(size: 15, design: .monospaced))
                .monospacedDigit()
                .selectableForeground(.secondary)
                .cell(row)
        }
        .width(85)
        .customizationID("noise")

        TableColumn("Security", value: \.network.security) { row in
            let security = row.network.security
            let isWeak = security == "Open" || security == "WEP"
            Label(security, systemImage: isWeak ? "exclamationmark.triangle.fill" : "lock.fill")
                .selectableForeground(isWeak ? Theme.warning : Color.primary)
                .cell(row)
        }
        .width(min: 90, ideal: 100)
        .customizationID("security")

        TableColumn("Last seen", value: \.lastSeen) { row in
            Group {
                if row.isActive {
                    Text("now")
                } else {
                    Text(row.lastSeen, format: .relative(presentation: .numeric))
                }
            }
            .selectableForeground(.secondary)
            .cell(row)
        }
        .width(min: 90, ideal: 110)
        .customizationID("lastSeen")
    }

    @TableColumnBuilder<TrackedNetwork, KeyPathComparator<TrackedNetwork>>
    private var extraColumns: some TableColumnContent<TrackedNetwork, KeyPathComparator<TrackedNetwork>> {
        TableColumn("BSSID", value: \.network.bssidText) { row in
            Text(row.network.bssidText)
                .font(.system(size: 14, design: .monospaced))
                .selectableForeground(.secondary)
                .cell(row)
        }
        .width(min: 130, ideal: 150)
        .customizationID("bssid")

        TableColumn("Frequency", value: \.network.frequencyMHz) { row in
            Text("\(row.network.frequencyMHz) MHz")
                .font(.system(size: 15, design: .monospaced))
                .monospacedDigit()
                .selectableForeground(.secondary)
                .cell(row)
        }
        .width(95)
        .customizationID("frequency")

        TableColumn("Signal %", value: \.network.signalPercent) { row in
            Text("\(row.network.signalPercent)%")
                .font(.system(size: 15, design: .monospaced))
                .monospacedDigit()
                .selectableForeground(.secondary)
                .cell(row)
        }
        .width(80)
        .customizationID("signalPercent")

        TableColumn("SNR", value: \.network.snrSortKey) { row in
            Text(row.network.snr.map { "\($0) dB" } ?? "—")
                .font(.system(size: 15, design: .monospaced))
                .monospacedDigit()
                .selectableForeground(.secondary)
                .cell(row)
        }
        .width(70)
        .customizationID("snr")

        TableColumn("Min", value: \.minRSSI) { row in
            dBm(row.minRSSI, row)
        }
        .width(85)
        .customizationID("min")

        TableColumn("Max", value: \.maxRSSI) { row in
            dBm(row.maxRSSI, row)
        }
        .width(85)
        .customizationID("max")
    }

    private func dBm(_ value: Int, _ row: TrackedNetwork) -> some View {
        Text("\(value) dBm")
            .font(.system(size: 15, design: .monospaced))
            .monospacedDigit()
            .selectableForeground(.secondary)
            .cell(row)
    }
}

private struct Sparkline: View {
    let samples: [SignalSample]
    let color: Color

    var body: some View {
        Canvas { context, size in
            // A lone sample is drawn as a flat line so new networks are visible immediately.
            var values = samples.suffix(30).map { Double($0.rssi) }
            if values.count == 1 { values.append(values[0]) }
            guard values.count > 1 else { return }
            var path = Path()
            for (i, value) in values.enumerated() {
                let x = size.width * Double(i) / Double(values.count - 1)
                let y = size.height * (1 - min(max((value + 100) / 80, 0), 1))
                if i == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            context.stroke(path, with: .color(color), lineWidth: 1.5)
        }
        .accessibilityHidden(true)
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
    /// Shared cell look: 15pt type and enough padding for ~40pt rows; inactive networks are dimmed.
    func cell(_ row: TrackedNetwork) -> some View {
        font(.system(size: 15)).padding(.vertical, 9).modifier(Dimmed(isDimmed: !row.isActive))
    }

    /// Colored and gray text turns white on the solid selection, where yellow and green fail contrast; bars keep their color.
    func selectableForeground(_ style: some ShapeStyle) -> some View {
        modifier(SelectableForeground(style: AnyShapeStyle(style)))
    }
}

private struct SelectableForeground: ViewModifier {
    let style: AnyShapeStyle
    @Environment(\.backgroundProminence) private var prominence

    func body(content: Content) -> some View {
        content.foregroundStyle(prominence == .increased ? AnyShapeStyle(.white) : style)
    }
}

private struct Dimmed: ViewModifier {
    let isDimmed: Bool
    @Environment(\.backgroundProminence) private var prominence

    // Any dimming on the solid selection drops white text below 4.5:1, so the selected row is never dimmed.
    func body(content: Content) -> some View {
        content.opacity(isDimmed && prominence != .increased ? 0.5 : 1)
    }
}
