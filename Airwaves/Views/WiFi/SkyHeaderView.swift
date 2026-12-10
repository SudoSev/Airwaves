import Charts
import SwiftUI

/// Narrow left column and wide right column (40/60), shared by the sky header and the channels row.
struct SplitRow<Left: View, Right: View>: View {
    var spacing: CGFloat = 24
    @ViewBuilder let left: Left
    @ViewBuilder let right: Right

    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .top, spacing: spacing) {
                left.frame(width: (geo.size.width - spacing) * 0.4, alignment: .topLeading)
                right.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

/// Plain-language hover explanations for the technical terms shown in the header and table.
enum Glossary {
    static let signal = "How strongly your device hears the router, in dBm. Closer to 0 is stronger: -50 is excellent, -70 is okay, -80 is poor."
    static let noise = "Background radio interference, in dBm. Lower (more negative) is better."
    static let snr = "Signal-to-noise ratio: how far the signal rises above the noise. Higher is better; 25 dB or more is good."
    static let channel = "The slice of the radio band the network uses. Networks on the same or overlapping channels compete for airtime."
    static let width = "How wide the channel is, in MHz. Wider channels can be faster but overlap more neighbors."
    static let standard = "The Wi-Fi generation the router supports, such as Wi-Fi 6 or Wi-Fi 7. Newer is generally faster."
    static let security = "How the network is protected. WPA3 is strongest, WPA2 is fine, Open and WEP are not safe."
    static let band = "The radio frequency range: 2.4 GHz reaches farther, 5 and 6 GHz are faster over shorter distances."
}

struct SkyHeaderView: View {
    let health: WiFiHealth
    let isLocationAuthorized: Bool
    let now: Date
    let requestLocation: () -> Void

    var body: some View {
        SplitRow {
            VStack(alignment: .leading, spacing: 12) {
                Text(isLocationAuthorized ? health.headline : "Allow Location to check your Wi-Fi.")
                    .font(.system(size: 34, weight: .semibold))
                Text(isLocationAuthorized
                     ? health.sentence
                     : "macOS hides network names until Airwaves can use Location.")
                    .font(.system(size: 14))
                    .opacity(0.92)
                if !isLocationAuthorized {
                    Button("Allow Location", action: requestLocation)
                        .buttonStyle(.plain)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(.white, lineWidth: 1))
                }
            }
            .foregroundStyle(.white)
            .fixedSize(horizontal: false, vertical: true)
        } right: {
            proofPanel
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 24)
        .frame(height: 236)
        .background(LinearGradient(gradient: Theme.sky(for: isLocationAuthorized ? health.tier : nil), startPoint: .top, endPoint: .bottom))
    }

    private var proofPanel: some View {
        Group {
            if let tracked = health.connected {
                HStack(spacing: 0) {
                    ConnectedStats(network: tracked.network)
                        .frame(width: 268, alignment: .leading)
                    Rectangle().fill(Theme.border).frame(width: 1)
                    SignalHistory(tracked: tracked, now: now)
                }
            } else {
                VStack(spacing: 4) {
                    Text(isLocationAuthorized ? "Not connected" : "Details hidden").font(.system(size: 15, weight: .semibold))
                    Text(isLocationAuthorized ? "Connect to a Wi-Fi network to see its signal." : "Your network's details appear once Location is allowed.")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondaryInk)
                }
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
    }
}

private struct ConnectedStats: View {
    let network: ScannedNetwork

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(network.ssid)
                .font(.system(size: 15, weight: .semibold))
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(network.rssi)")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(Theme.signalColor(for: network.rssi))
                Text("dBm · \(SignalTier(rssi: network.rssi).label)")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondaryInk)
                helpIcon(Glossary.signal)
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Signal \(network.rssi) dBm, \(SignalTier(rssi: network.rssi).label)")

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                GridRow {
                    stat("Noise", Glossary.noise, network.noise != 0 ? "\(network.noise) dBm" : "Unknown")
                    stat("SNR", Glossary.snr, network.snr.map { "\($0) dB" } ?? "Unknown", color: network.snr == nil ? Theme.ink : Theme.signalColor(for: network.rssi))
                }
                GridRow {
                    stat("Channel", Glossary.channel + " " + Glossary.width, "\(network.channelNumber) · \(network.channelWidthMHz) MHz")
                    stat("Standard", Glossary.standard, network.generation ?? "Unknown")
                }
                GridRow {
                    stat("Security", Glossary.security, network.security)
                    stat("Band", Glossary.band, network.band.rawValue)
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func helpIcon(_ text: String) -> some View {
        Image(systemName: "questionmark.circle")
            .font(.system(size: 10))
            .foregroundStyle(Theme.secondaryInk)
            .help(text)
    }

    private func stat(_ label: String, _ help: String, _ value: String, color: Color = Theme.ink) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 3) {
                Text(label).font(.system(size: 12)).foregroundStyle(Theme.secondaryInk)
                helpIcon(help)
            }
            Text(value).font(.system(size: 13, weight: .semibold)).foregroundStyle(color)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct SignalHistory: View {
    let tracked: TrackedNetwork
    let now: Date

    private static let window: TimeInterval = 15 * 60

    var body: some View {
        let start = now.addingTimeInterval(-Self.window)
        let samples = tracked.samples.filter { $0.date >= start }
        let low = samples.map(\.rssi).min() ?? tracked.network.rssi
        let high = samples.map(\.rssi).max() ?? tracked.network.rssi
        let avg = tracked.avgRSSI
        // Round outward to 10 dB so gridlines land on round numbers.
        let floor = Int((Double(low) / 10).rounded(.down)) * 10
        let ceiling = Int((Double(high) / 10).rounded(.up)) * 10

        VStack(alignment: .leading, spacing: 6) {
            Text("Signal, last 15 minutes")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.ink)
            if samples.count < 3 {
                Text("Collecting signal history. Check back in a few minutes.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondaryInk)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Chart {
                    RectangleMark(xStart: .value("Start", start), xEnd: .value("End", now), yStart: .value("Min", low), yEnd: .value("Max", high))
                        .foregroundStyle(Theme.neighborFill.opacity(0.75))
                    RuleMark(y: .value("Average", avg))
                        .foregroundStyle(Theme.neighborStroke)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    ForEach(samples, id: \.date) { sample in
                        LineMark(x: .value("Time", sample.date), y: .value("Signal", sample.rssi))
                            .foregroundStyle(Theme.ink)
                            .lineStyle(StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                    }
                    if let last = samples.last {
                        PointMark(x: .value("Time", last.date), y: .value("Signal", last.rssi))
                            .symbolSize(60)
                            .foregroundStyle(Theme.accent)
                    }
                    // Labels closer than 3 dB would overlap; a flat history shows only "avg".
                    let labels = [("max", high), ("avg", avg), ("min", low)].filter { $0.0 == "avg" || abs($0.1 - avg) >= 3 }
                    ForEach(labels, id: \.0) { name, value in
                        PointMark(x: .value("Time", now), y: .value("Signal", value))
                            .opacity(0)
                            .annotation(position: .trailing, spacing: 6) {
                                Text("\(name) \(value)").font(.system(size: 11)).foregroundStyle(Theme.secondaryInk).fixedSize()
                            }
                    }
                }
                .chartXScale(domain: start...now)
                .chartYScale(domain: floor...max(ceiling, floor + 10))
                .chartPlotStyle { $0.padding(.trailing, 56) }
                .chartXAxis {
                    AxisMarks(values: [start, now]) { value in
                        AxisValueLabel(anchor: value.index == 0 ? .topLeading : .topTrailing) {
                            Text(value.index == 0 ? "15 min ago" : "Now").font(.system(size: 11)).foregroundStyle(Theme.secondaryInk)
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .stride(by: 10)) { _ in
                        AxisGridLine().foregroundStyle(Theme.border)
                        AxisValueLabel().font(.system(size: 11)).foregroundStyle(Theme.secondaryInk)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Signal over the last 15 minutes")
                .accessibilityValue("Maximum \(high), average \(avg), minimum \(low) dBm")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }
}
