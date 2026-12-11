import Charts
import SwiftUI

struct SignalGraphView: View {
    let networks: [TrackedNetwork]
    let selectedBand: Band
    let now: Date

    @State private var hoveredID: ScannedNetwork.ID?

    private var bandNetworks: [TrackedNetwork] { networks.filter { $0.network.band == selectedBand } }

    private let window: TimeInterval = 15 * 60

    var body: some View {
        Group {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Signal, last 15 minutes")
                            .font(.system(size: 17, weight: .bold))
                        Text(countLabel(bandNetworks.count))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    if bandNetworks.isEmpty {
                        ContentUnavailableView("No networks", systemImage: "wifi.slash")
                            .frame(maxWidth: .infinity, minHeight: 300, maxHeight: .infinity)
                    } else {
                        chart.frame(minHeight: 300)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .card()
                SideList(networks: bandNetworks.map(\.network), hoveredID: $hoveredID)
            }
            .padding(16)
        }
        .onChange(of: selectedBand) { hoveredID = nil } // a highlight from another band would dim every line
    }

    private var chart: some View {
        let start = now.addingTimeInterval(-window)
        let ordered = bandNetworks.filter { $0.id != hoveredID } + bandNetworks.filter { $0.id == hoveredID }
        return Chart {
            ForEach(ordered) { tracked in
                let color = Theme.networkColor(for: tracked.network)
                let isHovered = tracked.id == hoveredID
                let dimmed = hoveredID != nil && !isHovered
                let dash: [CGFloat] = tracked.isActive ? [] : [4, 3]
                ForEach(tracked.samples.filter { $0.date >= start }, id: \.date) { sample in
                    LineMark(
                        x: .value("Time", sample.date),
                        y: .value("Signal", sample.rssi),
                        series: .value("AP", tracked.id)
                    )
                    .foregroundStyle(dimmed ? color.opacity(0.3) : color)
                    .lineStyle(StrokeStyle(lineWidth: isHovered ? 3 : 2, dash: dash))
                }
                // A lone sample draws no line, so mark the latest point.
                if let last = tracked.samples.last, last.date >= start {
                    PointMark(x: .value("Time", last.date), y: .value("Signal", last.rssi))
                        .symbolSize(isHovered ? 40 : 20)
                        .foregroundStyle(dimmed ? color.opacity(0.3) : color)
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location): hoveredID = network(at: location, proxy: proxy, geo: geo)
                        case .ended: hoveredID = nil
                        }
                    }
            }
        }
        .chartLegend(.hidden)
        // Room for a time label on the newest tick; without it Charts truncates that label at the edge.
        .chartXScale(domain: start...now, range: .plotDimension(endPadding: 24))
        .chartYScale(domain: -100 ... -20)
        .chartXAxis {
            AxisMarks { _ in
                AxisGridLine().foregroundStyle(Theme.border)
                AxisTick().foregroundStyle(Theme.border)
                AxisValueLabel(format: .dateTime.hour().minute())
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

    /// The network with the sample closest to the cursor in time, then closest in dBm.
    private func network(at location: CGPoint, proxy: ChartProxy, geo: GeometryProxy) -> ScannedNetwork.ID? {
        guard let plotFrame = proxy.plotFrame else { return nil }
        let origin = geo[plotFrame].origin
        guard let date = proxy.value(atX: location.x - origin.x, as: Date.self),
              let dBm = proxy.value(atY: location.y - origin.y, as: Double.self)
        else { return nil }
        return bandNetworks
            .compactMap { tracked -> (id: String, distance: Double)? in
                guard let sample = tracked.samples.min(by: {
                    abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
                }) else { return nil }
                return (tracked.id, abs(Double(sample.rssi) - dBm))
            }
            .min { $0.distance < $1.distance }?
            .id
    }
}
