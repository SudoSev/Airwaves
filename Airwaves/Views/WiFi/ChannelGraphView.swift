import Charts
import SwiftUI

struct ChannelGraphView: View {
    let networks: [ScannedNetwork]
    let selectedBand: Band
    var inactiveIDs: Set<ScannedNetwork.ID> = []

    @State private var hoveredID: ScannedNetwork.ID?

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            BandCard(band: selectedBand, networks: networks, inactiveIDs: inactiveIDs, hoveredID: $hoveredID)
            SideList(networks: networks, hoveredID: $hoveredID)
        }
        .padding(16)
        .onChange(of: selectedBand) { hoveredID = nil } // a highlight from another band would dim every curve
    }
}

private extension Band {
    var xDomain: ClosedRange<Double> {
        switch self {
        case .ghz2_4: return -1...16
        case .ghz5:   return 30...182
        case .ghz6:   return -1...235
        }
    }

    var ticks: [Int] {
        switch self {
        case .ghz2_4: return [1, 3, 6, 9, 11, 14]
        case .ghz5:   return [36, 44, 52, 60, 100, 108, 116, 124, 132, 140, 149, 157, 165]
        case .ghz6:   return [1, 17, 33, 49, 65, 81, 97, 113, 129, 145, 161, 177, 193, 209, 225]
        }
    }
}

extension View {
    func card() -> some View {
        background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border, lineWidth: 1))
    }
}

func countLabel(_ count: Int) -> String {
    "\(count) \(count == 1 ? "network" : "networks")"
}

private struct BandCard: View {
    let band: Band
    let networks: [ScannedNetwork]
    let inactiveIDs: Set<ScannedNetwork.ID>
    @Binding var hoveredID: ScannedNetwork.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(band.rawValue) spectrum")
                    .font(.system(size: 17, weight: .bold))
                Text(countLabel(networks.count))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            if networks.isEmpty {
                ContentUnavailableView("No networks", systemImage: "wifi.slash")
                    .frame(maxWidth: .infinity, minHeight: 300, maxHeight: .infinity)
            } else {
                SpectrumChart(band: band, networks: networks, inactiveIDs: inactiveIDs, hoveredID: $hoveredID)
                    .frame(minHeight: 300)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .card()
    }
}

private struct SpectrumVertex: Identifiable {
    let id = UUID()
    let channel: Double
    let rssi: Double
}

private struct SpectrumChart: View {
    let band: Band
    let networks: [ScannedNetwork]
    let inactiveIDs: Set<ScannedNetwork.ID>
    @Binding var hoveredID: ScannedNetwork.ID?

    private let noiseFloor: Double = -100

    var body: some View {
        GeometryReader { geo in chart(labelled: labelledIDs(networks, band: band, plotSize: geo.size)) }
    }

    private func chart(labelled topIDs: Set<ScannedNetwork.ID>) -> some View {
        // Hovered network last so it draws on top.
        let ordered = networks.filter { $0.id != hoveredID } + networks.filter { $0.id == hoveredID }
        return Chart {
            ForEach(ordered) { network in
                let color = Theme.networkColor(for: network)
                let isHovered = network.id == hoveredID
                let dimmed = hoveredID != nil && !isHovered
                ForEach(trapezoidPoints(for: network)) { pt in
                    AreaMark(
                        x: .value("Channel", pt.channel),
                        yStart: .value("Floor", noiseFloor),
                        yEnd: .value("RSSI", pt.rssi),
                        series: .value("AP", network.id)
                    )
                    .foregroundStyle(color.opacity(isHovered ? 0.30 : dimmed ? 0.04 : 0.16))
                    .interpolationMethod(.monotone)

                    LineMark(
                        x: .value("Channel", pt.channel),
                        y: .value("RSSI", pt.rssi),
                        series: .value("AP", network.id)
                    )
                    .foregroundStyle(dimmed ? color.opacity(0.3) : color)
                    .lineStyle(StrokeStyle(lineWidth: isHovered ? 3 : 2, dash: inactiveIDs.contains(network.id) ? [4, 3] : []))
                    .interpolationMethod(.monotone)
                }

                // Peak SSID annotation above the center channel: top 5 by default, only the hovered one on hover
                if hoveredID == nil ? topIDs.contains(network.id) : isHovered {
                    PointMark(
                        x: .value("Channel", Double(network.centerChannel)),
                        y: .value("RSSI", Double(network.rssi))
                    )
                    .opacity(0)
                    .annotation(position: .top, spacing: 2) {
                        Text(network.ssid)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location):
                            hoveredID = network(at: location, proxy: proxy, geo: geo)
                        case .ended:
                            hoveredID = nil
                        }
                    }
            }
        }
        .chartLegend(.hidden)
        .chartXScale(domain: band.xDomain)
        .chartYScale(domain: -100 ... -20)
        .chartXAxis {
            AxisMarks(values: band.ticks) { value in
                AxisGridLine().foregroundStyle(Theme.border)
                AxisTick().foregroundStyle(Theme.border)
                AxisValueLabel {
                    if let ch = value.as(Int.self) { Text("\(ch)") }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: [-90, -70, -50, -30]) { value in
                AxisGridLine().foregroundStyle(Theme.border)
                AxisValueLabel {
                    if let dbm = value.as(Int.self) { Text("\(dbm)") }
                }
            }
        }
    }

    /// The curve whose top is closest above the cursor, among those spanning the cursor's channel.
    private func network(at location: CGPoint, proxy: ChartProxy, geo: GeometryProxy) -> ScannedNetwork.ID? {
        guard let plotFrame = proxy.plotFrame else { return nil }
        let origin = geo[plotFrame].origin
        guard let channel = proxy.value(atX: location.x - origin.x, as: Double.self),
              let dBm = proxy.value(atY: location.y - origin.y, as: Double.self)
        else { return nil }
        return networks
            .filter { $0.spectrumSpan.contains(channel) && Double($0.rssi) >= dBm }
            .min { abs(Double($0.rssi) - dBm) < abs(Double($1.rssi) - dBm) }?
            .id
    }

    /// 4-point trapezoid over the network's true spectral extent (see `ScannedNetwork.spectrumSpan`).
    private func trapezoidPoints(for network: ScannedNetwork) -> [SpectrumVertex] {
        let span = network.spectrumSpan
        let shoulder = (span.upperBound - span.lowerBound) / 2 * 0.7
        let center = Double(network.centerChannel)
        let peak = max(Double(network.rssi), noiseFloor + 2)

        return [
            SpectrumVertex(channel: span.lowerBound, rssi: noiseFloor),
            SpectrumVertex(channel: center - shoulder, rssi: peak),
            SpectrumVertex(channel: center + shoulder, rssi: peak),
            SpectrumVertex(channel: span.upperBound, rssi: noiseFloor)
        ]
    }
}

/// Up to 5 strongest named networks whose label boxes don't overlap, strongest first.
/// Label geometry is estimated: ~7 pt per character, 16 pt tall, centered above the peak.
func labelledIDs(_ networks: [ScannedNetwork], band: Band, plotSize: CGSize, floor: Double = -100, ceiling: Double = -20) -> Set<ScannedNetwork.ID> {
    let x = band.xDomain
    var placed: [CGRect] = []
    var ids: Set<ScannedNetwork.ID> = []
    for n in networks.filter({ !$0.isHidden }).sorted(by: { $0.rssi > $1.rssi }) {
        let w = Double(n.ssid.count) * 7
        let cx = (Double(n.centerChannel) - x.lowerBound) / (x.upperBound - x.lowerBound) * plotSize.width
        let by = (ceiling - Double(n.rssi)) / (ceiling - floor) * plotSize.height
        let box = CGRect(x: cx - w / 2, y: by - 16, width: w, height: 16)
        if placed.contains(where: { $0.intersects(box) }) { continue }
        placed.append(box)
        ids.insert(n.id)
        if ids.count == 5 { break }
    }
    return ids
}

struct SideList: View {
    let networks: [ScannedNetwork]
    @Binding var hoveredID: ScannedNetwork.ID?

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 10) {
            Text("Strongest first")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
            ForEach(networks.filter { !$0.isHidden }.sorted { $0.rssi > $1.rssi }) { network in
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Theme.networkColor(for: network))
                        .frame(width: 10, height: 10)
                    Text(network.ssid)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text("\(network.rssi) dBm")
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(Theme.signalColor(for: network.rssi))
                }
                .padding(.horizontal, 4)
                .background(
                    Theme.networkColor(for: network).opacity(hoveredID == network.id ? 0.12 : 0),
                    in: RoundedRectangle(cornerRadius: 6)
                )
                .contentShape(Rectangle())
                .onHover { hoveredID = $0 ? network.id : nil }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .frame(width: 260)
        .frame(maxHeight: .infinity, alignment: .top)
        .card()
    }
}
