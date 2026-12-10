import Charts
import SwiftUI

struct ChannelGraphView: View {
    let networks: [ScannedNetwork]
    let selectedBand: Band?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if let selectedBand {
                    BandSpectrumChart(
                        title: "\(selectedBand.rawValue) Spectrum",
                        networks: networks,
                        xDomain: domain(for: selectedBand),
                        axisValues: ticks(for: selectedBand)
                    )
                    .frame(minHeight: 380)
                } else {
                    BandSpectrumChart(
                        title: "2.4 GHz Band",
                        networks: networks.filter { $0.band == .ghz2_4 },
                        xDomain: 0...15,
                        axisValues: [1, 6, 11, 14]
                    )
                    BandSpectrumChart(
                        title: "5 GHz Band",
                        networks: networks.filter { $0.band == .ghz5 },
                        xDomain: 30...180,
                        axisValues: [36, 48, 64, 100, 116, 132, 149, 165]
                    )
                    BandSpectrumChart(
                        title: "6 GHz Band (Wi-Fi 6E / 7)",
                        networks: networks.filter { $0.band == .ghz6 },
                        xDomain: 1...235,
                        axisValues: [1, 33, 65, 97, 129, 161, 193, 225]
                    )
                }
            }
            .padding()
        }
    }

    private func domain(for band: Band) -> ClosedRange<Double> {
        switch band {
        case .ghz2_4: return 0...15
        case .ghz5:   return 30...180
        case .ghz6:   return 1...235
        }
    }

    private func ticks(for band: Band) -> [Int] {
        switch band {
        case .ghz2_4: return [1, 3, 6, 9, 11, 14]
        case .ghz5:   return [36, 44, 52, 60, 100, 108, 116, 124, 132, 140, 149, 157, 165]
        case .ghz6:   return [1, 17, 33, 49, 65, 81, 97, 113, 129, 145, 161, 177, 193, 209, 225]
        }
    }
}

private struct SpectrumVertex: Identifiable {
    let id = UUID()
    let channel: Double
    let rssi: Double
}

private struct BandSpectrumChart: View {
    let title: String
    let networks: [ScannedNetwork]
    let xDomain: ClosedRange<Double>
    let axisValues: [Int]

    private let noiseFloor: Double = -100

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.headline)
                Spacer()
                Text("\(networks.count) networks")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if networks.isEmpty {
                ContentUnavailableView(
                    "No Networks Detected",
                    systemImage: "wifi.slash",
                    description: Text("No access points found on this band during the last scan.")
                )
                .frame(height: 180)
                .background(Color(nsColor: .controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                Chart {
                    ForEach(networks) { network in
                        let points = trapezoidPoints(for: network)
                        ForEach(points) { pt in
                            AreaMark(
                                x: .value("Channel", pt.channel),
                                yStart: .value("Floor", noiseFloor),
                                yEnd: .value("RSSI", pt.rssi),
                                series: .value("AP", network.id)
                            )
                            .foregroundStyle(by: .value("Network", "\(network.ssid) (Ch \(network.channelNumber))"))
                            .opacity(0.18)

                            LineMark(
                                x: .value("Channel", pt.channel),
                                y: .value("RSSI", pt.rssi),
                                series: .value("AP", network.id)
                            )
                            .foregroundStyle(by: .value("Network", "\(network.ssid) (Ch \(network.channelNumber))"))
                            .lineStyle(StrokeStyle(lineWidth: 2))
                        }

                        // Peak SSID annotation above the center channel
                        PointMark(
                            x: .value("Channel", Double(network.centerChannel)),
                            y: .value("RSSI", Double(network.rssi))
                        )
                        .opacity(0)
                        .annotation(position: .top, spacing: 2) {
                            Text(network.ssid)
                                .font(.caption2.weight(.semibold))
                                .lineLimit(1)
                                .fixedSize()
                        }
                    }
                }
                .chartXScale(domain: xDomain)
                .chartYScale(domain: -100 ... -20)
                .chartXAxis {
                    AxisMarks(values: axisValues) { value in
                        AxisGridLine()
                        AxisTick()
                        AxisValueLabel {
                            if let ch = value.as(Int.self) {
                                Text("\(ch)")
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(values: [-100, -80, -60, -40, -20]) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let dbm = value.as(Int.self) {
                                Text("\(dbm) dBm")
                            }
                        }
                    }
                }
                .chartLegend(position: .bottom, spacing: 8)
                .frame(minHeight: 220)
                .padding(12)
                .background(Color(nsColor: .controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    /// Builds a 4-point trapezoid representing channel center and bandwidth spread.
    /// Spans the network's true spectral extent (see `ScannedNetwork.spectrumSpan`).
    private func trapezoidPoints(for network: ScannedNetwork) -> [SpectrumVertex] {
        let span = network.spectrumSpan
        let halfSpan = (span.upperBound - span.lowerBound) / 2
        let shoulder = halfSpan * 0.65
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
