import Charts
import SwiftUI

/// Claim and nearby list on the left, spectrum chart on the right.
struct ChannelGraphView: View {
    /// Networks drawn on the graph (the selected band, already filtered).
    let networks: [ScannedNetwork]
    /// Every active, named network on any band, for the "Nearby" count.
    let allNetworks: [ScannedNetwork]
    let health: WiFiHealth
    let selectedBand: Band

    @State private var hoveredID: ScannedNetwork.ID?

    /// Yours only counts on the band it lives on.
    private var mine: ScannedNetwork? {
        health.connected?.network.band == selectedBand ? health.connected?.network : nil
    }

    var body: some View {
        SplitRow {
            claimColumn
        } right: {
            SpectrumPanel(
                band: selectedBand, networks: networks, mine: mine,
                overlapping: health.overlapping.filter { o in networks.contains { $0.id == o.id } },
                overlapIsWeak: health.overlapIsWeak, hoveredID: $hoveredID
            )
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 24)
        .onChange(of: selectedBand) { hoveredID = nil } // a highlight from another band would dim every curve
    }

    private var nearby: [ScannedNetwork] {
        networks
            .filter { !$0.isHidden && $0.id != mine?.id }
            .sorted { $0.rssi > $1.rssi }
    }

    private var claimColumn: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(claimHeadline)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Theme.ink)
            if let sentence = claimSentence {
                Text(sentence)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.secondaryInk)
            }
            VStack(spacing: 0) {
                HStack {
                    Text("Nearby").fontWeight(.semibold).foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(countLabel(allNetworks.count)), \(allNetworks.filter { $0.band == selectedBand }.count) on \(selectedBand.rawValue)")
                        .foregroundStyle(Theme.secondaryInk)
                }
                .font(.system(size: 13))
                .padding(.bottom, 6)
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(nearby.prefix(8)) { row($0) }
                    }
                }
                .scrollIndicators(.hidden)
            }
            .padding(.top, 16)
        }
    }

    private var claimHeadline: String {
        if health.connected == nil { return health.headline }
        return mine == nil ? "You're connected to a \(health.connected?.network.band.rawValue ?? "") network." : health.overlapHeadline
    }

    private var claimSentence: String? {
        if health.connected == nil { return health.sentence }
        guard mine != nil else { return nil }
        return [health.overlapSentence, health.quieterSentence].compactMap { $0 }.joined(separator: "\n")
    }

    private func row(_ network: ScannedNetwork) -> some View {
        let color = Theme.signalColor(for: network.rssi)
        return HStack(spacing: 0) {
            Circle().fill(Theme.networkColor(for: network)).frame(width: 8, height: 8).padding(.trailing, 8) // matches its curve in the graph
            Text(network.ssid).lineLimit(1).foregroundStyle(Theme.ink)
            Spacer(minLength: 8)
            Text("Ch \(network.channelNumber)").foregroundStyle(Theme.secondaryInk).frame(width: 56, alignment: .leading)
            (Text(SignalTier(rssi: network.rssi).label).foregroundStyle(color) + Text(" \(network.rssi)").foregroundStyle(Theme.ink))
                .fontWeight(.medium)
                .frame(width: 96, alignment: .trailing)
        }
        .font(.system(size: 13))
        .frame(height: 30)
        .background(Theme.accent.opacity(hoveredID == network.id ? 0.10 : 0))
        .contentShape(Rectangle())
        .onHover { hoveredID = $0 ? network.id : nil }
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.border).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}

private extension ScannedNetwork {
    var peakLabel: String { "\(shortSSID) · \(SignalTier(rssi: rssi).label)" }

    /// Middle-truncated to 16 characters so crowded graphs stay readable.
    private var shortSSID: String {
        ssid.count <= 16 ? ssid : "\(ssid.prefix(8))…\(ssid.suffix(7))"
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

private struct SpectrumPanel: View {
    let band: Band
    let networks: [ScannedNetwork]
    let mine: ScannedNetwork?
    let overlapping: [ScannedNetwork]
    let overlapIsWeak: Bool
    @Binding var hoveredID: ScannedNetwork.ID?

    var body: some View {
        VStack(spacing: 8) {
            if networks.isEmpty {
                ContentUnavailableView("No networks", systemImage: "wifi.slash")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                SpectrumChart(
                    band: band, networks: networks, mine: mine, overlapping: overlapping,
                    overlapIsWeak: overlapIsWeak, hoveredID: $hoveredID
                )
            }
            HStack(spacing: 14) {
                // Axis title lives here: chartXAxisLabel made Charts drop most channel tick labels.
                Text("Channel").foregroundStyle(Theme.secondaryInk)
                Spacer()
                legend("You", fill: Theme.accent.opacity(0.12), stroke: Theme.accent)
                legend("Overlap", fill: Theme.overlap.opacity(0.3), stroke: Theme.overlap)
            }
            .font(.system(size: 11))
            .foregroundStyle(Theme.secondaryInk)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.border, lineWidth: 1))
    }

    private func legend(_ title: String, fill: Color, stroke: Color) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2).fill(fill)
                .overlay(RoundedRectangle(cornerRadius: 2).stroke(stroke, lineWidth: 1.5))
                .frame(width: 14, height: 9)
            Text(title)
        }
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
    let mine: ScannedNetwork?
    let overlapping: [ScannedNetwork]
    let overlapIsWeak: Bool
    @Binding var hoveredID: ScannedNetwork.ID?

    private let noiseFloor: Double = -100

    private var neighbors: [ScannedNetwork] { networks.filter { $0.id != mine?.id } }

    var body: some View {
        // Plot area is the view minus the axis labels (~40 pt left, ~24 pt bottom).
        GeometryReader { geo in chart(labelled: labelledIDs(networks, band: band, plotSize: CGSize(width: geo.size.width - 40, height: geo.size.height - 24), ceiling: -30)) }
    }

    private func chart(labelled topIDs: Set<ScannedNetwork.ID>) -> some View {
        // Hovered network last so it draws on top.
        let ordered = neighbors.filter { $0.id != hoveredID } + neighbors.filter { $0.id == hoveredID }
        return Chart {
            ForEach(ordered) { network in
                let isHovered = network.id == hoveredID
                let dimmed = hoveredID != nil && !isHovered
                ForEach(trapezoidPoints(for: network)) { pt in
                    AreaMark(
                        x: .value("Channel", pt.channel),
                        yStart: .value("Floor", noiseFloor),
                        yEnd: .value("RSSI", pt.rssi),
                        series: .value("AP", network.id)
                    )
                    .foregroundStyle(Theme.networkColor(for: network).opacity(isHovered ? 0.3 : 0)) // outlines only: stacked fills blend into mud

                    LineMark(
                        x: .value("Channel", pt.channel),
                        y: .value("RSSI", pt.rssi),
                        series: .value("AP", network.id)
                    )
                    .foregroundStyle(Theme.networkColor(for: network).opacity(dimmed ? 0.3 : 1))
                    .lineStyle(StrokeStyle(lineWidth: isHovered ? 2.5 : 1.5))
                }

                // Peak SSID annotation above the center channel: top 12 by default, only the hovered one on hover
                if hoveredID == nil ? topIDs.contains(network.id) : isHovered {
                    PointMark(
                        x: .value("Channel", Double(network.centerChannel)),
                        y: .value("RSSI", Double(network.rssi))
                    )
                    .opacity(0)
                    .annotation(position: .top, spacing: 2) {
                        Text(network.peakLabel)
                            .font(.system(size: 11, weight: isHovered ? .semibold : .regular))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
            }

            if let mine {
                ForEach(overlapping) { other in
                    ForEach(overlapPoints(mine, other)) { pt in
                        AreaMark(
                            x: .value("Channel", pt.channel),
                            yStart: .value("Floor", noiseFloor),
                            yEnd: .value("RSSI", pt.rssi),
                            series: .value("Overlap", "overlap-\(other.id)")
                        )
                        .foregroundStyle(Theme.overlap.opacity(0.3))
                    }
                }
                ForEach(trapezoidPoints(for: mine)) { pt in
                    AreaMark(
                        x: .value("Channel", pt.channel),
                        yStart: .value("Floor", noiseFloor),
                        yEnd: .value("RSSI", pt.rssi),
                        series: .value("AP", mine.id)
                    )
                    .foregroundStyle(Theme.accent.opacity(0.12))

                    LineMark(
                        x: .value("Channel", pt.channel),
                        y: .value("RSSI", pt.rssi),
                        series: .value("AP", mine.id)
                    )
                    .foregroundStyle(Theme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 2))
                }
                PointMark(x: .value("Channel", Double(mine.centerChannel)), y: .value("RSSI", Double(mine.rssi)))
                    .opacity(0)
                    .annotation(position: .top, spacing: 2) {
                        Text("\(mine.ssid) \(mine.rssi) dBm")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.accent)
                            .fixedSize()
                    }
                if let other = overlapping.first {
                    PointMark(
                        x: .value("Channel", min(mine.spectrumSpan.upperBound, other.spectrumSpan.upperBound)),
                        y: .value("RSSI", Double(min(mine.rssi, other.rssi)))
                    )
                    .symbolSize(24)
                    .foregroundStyle(Theme.overlap)
                    .annotation(
                        position: .topTrailing, spacing: 6,
                        overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))
                    ) { callout(for: other) }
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
        .chartYScale(domain: -100 ... -30)
        .chartXAxis {
            AxisMarks(values: band.ticks) { value in
                AxisValueLabel {
                    if let ch = value.as(Int.self) { Text("\(ch)") }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: Array(stride(from: -100, through: -40, by: 10))) { value in
                AxisGridLine().foregroundStyle(Theme.border.opacity(0.6))
                AxisValueLabel {
                    if let dbm = value.as(Int.self) { Text("\(dbm)") }
                }
            }
        }
        .chartPlotStyle { $0.border(Theme.border, width: 1) }
        .font(.system(size: 11))
        .foregroundStyle(Theme.secondaryInk)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(band.rawValue) channel graph")
        .accessibilityValue(mine.map { "Your network \($0.ssid) at \($0.rssi) dBm, \(overlapping.count) overlapping" } ?? "\(networks.count) networks")
    }

    private func callout(for other: ScannedNetwork) -> some View {
        (Text(other.ssid).fontWeight(.semibold).foregroundStyle(Theme.ink)
            + Text(" · \(other.rssi) dBm · \(overlapIsWeak ? "little effect" : "competes")").foregroundStyle(Theme.secondaryInk))
            .font(.system(size: 12))
            .fixedSize()
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.overlap.opacity(0.5), lineWidth: 1))
    }

    /// The neighbor whose top is closest above the cursor, among those spanning the cursor's channel.
    private func network(at location: CGPoint, proxy: ChartProxy, geo: GeometryProxy) -> ScannedNetwork.ID? {
        guard let plotFrame = proxy.plotFrame else { return nil }
        let origin = geo[plotFrame].origin
        guard let channel = proxy.value(atX: location.x - origin.x, as: Double.self),
              let dBm = proxy.value(atY: location.y - origin.y, as: Double.self)
        else { return nil }
        return neighbors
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

    /// The lower of the two trapezoids across the channels they share.
    private func overlapPoints(_ a: ScannedNetwork, _ b: ScannedNetwork) -> [SpectrumVertex] {
        let pa = trapezoidPoints(for: a), pb = trapezoidPoints(for: b)
        let lo = max(a.spectrumSpan.lowerBound, b.spectrumSpan.lowerBound)
        let hi = min(a.spectrumSpan.upperBound, b.spectrumSpan.upperBound)
        // shortcut: samples only at the vertices, so a crossing between two vertices is drawn as a straight line.
        let xs = ([lo, hi] + (pa + pb).map(\.channel).filter { $0 > lo && $0 < hi }).sorted()
        return xs.map { SpectrumVertex(channel: $0, rssi: min(level(pa, at: $0), level(pb, at: $0))) }
    }

    /// Linear interpolation over points sorted by channel.
    private func level(_ points: [SpectrumVertex], at x: Double) -> Double {
        for (p, q) in zip(points, points.dropFirst()) where x >= p.channel && x <= q.channel {
            return q.channel == p.channel ? q.rssi : p.rssi + (q.rssi - p.rssi) * (x - p.channel) / (q.channel - p.channel)
        }
        return noiseFloor
    }
}

/// Up to 12 strongest named networks whose label boxes don't overlap, strongest first, about one per 70 pt of plot width.
/// Label geometry is estimated: ~7 pt per character, 16 pt tall, centered above the peak.
func labelledIDs(_ networks: [ScannedNetwork], band: Band, plotSize: CGSize, floor: Double = -100, ceiling: Double = -20) -> Set<ScannedNetwork.ID> {
    let x = band.xDomain
    var placed: [CGRect] = []
    var ids: Set<ScannedNetwork.ID> = []
    let limit = min(12, max(1, Int(plotSize.width / 70)))
    for n in networks.filter({ !$0.isHidden }).sorted(by: { $0.rssi > $1.rssi }) {
        let w = Double(n.peakLabel.count) * 7
        let cx = (Double(n.centerChannel) - x.lowerBound) / (x.upperBound - x.lowerBound) * plotSize.width
        let by = (ceiling - Double(n.rssi)) / (ceiling - floor) * plotSize.height
        let box = CGRect(x: cx - w / 2, y: by - 18, width: w, height: 18)
        if placed.contains(where: { $0.intersects(box) }) { continue }
        placed.append(box)
        ids.insert(n.id)
        if ids.count == limit { break }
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
