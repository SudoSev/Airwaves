import Charts
import SwiftUI

struct ChannelGraphView: View {
    let networks: [ScannedNetwork]
    let selectedBand: Band?

    var body: some View {
        ScrollView {
            Group {
                if let selectedBand {
                    HStack(alignment: .top, spacing: 16) {
                        BandCard(band: selectedBand, networks: networks, large: true)
                        SideList(groups: [(selectedBand, networks)], showsBandHeaders: false)
                    }
                } else {
                    HStack(alignment: .top, spacing: 16) {
                        VStack(spacing: 12) {
                            ForEach(Band.allCases) { band in
                                BandCard(band: band, networks: networks.filter { $0.band == band }, large: false)
                            }
                        }
                        SideList(groups: Band.allCases.map { band in (band, networks.filter { $0.band == band }) }, showsBandHeaders: true)
                    }
                }
            }
            .padding(16)
        }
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

private extension View {
    func card() -> some View {
        background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border, lineWidth: 1))
    }
}

private func countLabel(_ count: Int) -> String {
    "\(count) \(count == 1 ? "network" : "networks")"
}

private struct BandCard: View {
    let band: Band
    let networks: [ScannedNetwork]
    let large: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(large ? "\(band.rawValue) spectrum" : band.rawValue)
                    .font(.system(size: large ? 17 : 16, weight: .bold))
                Text(countLabel(networks.count))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            if networks.isEmpty {
                ContentUnavailableView("No networks", systemImage: "wifi.slash")
                    .frame(maxWidth: .infinity)
                    .frame(height: large ? 380 : 120)
            } else {
                SpectrumChart(band: band, networks: networks)
                    .frame(height: large ? 380 : 190)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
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

    private let noiseFloor: Double = -100

    var body: some View {
        Chart {
            ForEach(networks) { network in
                let color = Theme.networkColor(for: network)
                ForEach(trapezoidPoints(for: network)) { pt in
                    AreaMark(
                        x: .value("Channel", pt.channel),
                        yStart: .value("Floor", noiseFloor),
                        yEnd: .value("RSSI", pt.rssi),
                        series: .value("AP", network.id)
                    )
                    .foregroundStyle(color.opacity(0.16))
                    .interpolationMethod(.monotone)

                    LineMark(
                        x: .value("Channel", pt.channel),
                        y: .value("RSSI", pt.rssi),
                        series: .value("AP", network.id)
                    )
                    .foregroundStyle(color)
                    .lineStyle(StrokeStyle(lineWidth: 2))
                    .interpolationMethod(.monotone)
                }

                // Peak SSID annotation above the center channel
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

private struct SideList: View {
    let groups: [(band: Band, networks: [ScannedNetwork])]
    let showsBandHeaders: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !showsBandHeaders {
                Text("Strongest first")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            ForEach(groups.filter { !$0.networks.isEmpty }, id: \.band) { group in
                if showsBandHeaders {
                    Text(group.band.rawValue)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.bandColor(for: group.band))
                        .padding(.top, 4)
                }
                ForEach(group.networks.sorted { $0.rssi > $1.rssi }) { network in
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Theme.networkColor(for: network))
                            .frame(width: 10, height: 10)
                        Text(network.ssid)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text("\(network.rssi)")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(Theme.signalColor(for: network.rssi))
                    }
                }
            }
        }
        .padding(16)
        .frame(width: 260, alignment: .topLeading)
        .card()
    }
}
