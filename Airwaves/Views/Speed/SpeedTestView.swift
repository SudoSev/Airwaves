import Charts
import SwiftUI

struct SpeedTestView: View {
    let model: SpeedTestModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var chartMetric = ChartMetric.download

    var body: some View {
        VStack(spacing: 0) {
            ScreenBar(title: "Speed Test")
            header
            if case .idle = model.state, model.history.isEmpty {
                ContentUnavailableView("No tests yet", systemImage: "speedometer", description: Text("Click Start Test to measure your internet speed."))
                    .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    if !model.history.isEmpty {
                        historySection.padding(20)
                    }
                }
            }
        }
        .background(Theme.windowBackground)
    }

    private var header: some View {
        let copy = headerCopy
        return SkyHeader(tier: copy.tier, headline: copy.headline, sentence: copy.sentence) {
            switch model.state {
            case .idle: Button("Start Test", action: model.start).buttonStyle(SkyButtonStyle())
            case .running(let since):
                HStack(spacing: 12) {
                    // Updates once per second; no animation.
                    TimelineView(.periodic(from: since, by: 1)) { context in
                        Text("\(Int(context.date.timeIntervalSince(since))) s").monospacedDigit()
                    }
                    Button("Stop", action: model.stop).buttonStyle(SkyButtonStyle())
                }
            case .result: Button("Run Again", action: model.start).buttonStyle(SkyButtonStyle())
            case .failed: Button("Try Again", action: model.start).buttonStyle(SkyButtonStyle())
            }
        } panel: {
            panel
        }
    }

    private var headerCopy: (tier: SignalTier?, headline: String, sentence: String) {
        switch model.state {
        case .idle:
            (nil, "How fast is your internet?", "Measures download, upload and responsiveness using Apple's test servers. Uses some data on your plan.")
        case .running:
            (nil, "Testing your speed...", "This takes about half a minute.")
        case .failed:
            (nil, "The test could not complete.", "Check your internet connection and try again.")
        case .result(let result):
            switch (result.output.dlThroughput ?? 0) / 1_000_000 {
            case 100...: (.good, "Your internet is fast.", "Good for 4K streaming, video calls and big downloads.")
            case 25...: (.fair, "Your internet is fine for most things.", "Good for HD video, video calls and browsing. Big downloads take a while.")
            default: (.weak, "Your internet is slow.", "Browsing and email are fine. Video and big downloads may struggle.")
            }
        }
    }

    @ViewBuilder private var panel: some View {
        switch model.state {
        case .running:
            dialPanel(download: model.liveDownload, upload: model.liveUpload, responsiveness: nil)
        case .result(let result):
            dialPanel(
                download: (result.output.dlThroughput ?? 0) / 1_000_000,
                upload: (result.output.ulThroughput ?? 0) / 1_000_000,
                responsiveness: result.output.responsiveness
            )
        case .idle, .failed:
            VStack(spacing: 4) {
                Text("No results yet").font(.system(size: 15, weight: .semibold))
                Text("Your download, upload and responsiveness appear here.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondaryInk)
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func dialPanel(download: Double, upload: Double, responsiveness: Double?) -> some View {
        // Log scale: 1 Mbps is empty, 1000 Mbps is full.
        let fraction = log10(min(max(download, 1), 1000)) / 3
        return VStack(spacing: 10) {
            ZStack(alignment: .bottom) {
                // Full circle sized to the dial width, then cropped to its top half.
                ZStack {
                    Circle().trim(from: 0.5, to: 1)
                        .stroke(Theme.accent.opacity(0.15), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    Circle().trim(from: 0.5, to: 0.5 + fraction / 2)
                        .stroke(Theme.accent, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: fraction)
                }
                .padding(6)
                .frame(width: 180, height: 180)
                .frame(height: 96, alignment: .top)
                .clipped()
                VStack(spacing: 0) {
                    VStack(spacing: 0) {
                        rollingNumber(download, size: 34)
                        Text("Mbps").font(.system(size: 13)).foregroundStyle(Theme.secondaryInk)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Download \(SpeedTest.formatNumber(download, decimals: 1)) Mbps")
                    HStack(spacing: 3) {
                        Text("Download").font(.system(size: 13)).foregroundStyle(Theme.secondaryInk)
                        InfoButton(term: "Download", text: Glossary.download)
                    }
                }
            }
            HStack(spacing: 28) {
                labeled("Upload", Glossary.upload, rollingNumber(upload, size: 17), unit: "Mbps")
                labeled("Responsiveness", Glossary.responsiveness, responsiveness.map { rollingNumber($0, size: 17, decimals: 0) }, unit: "RPM")
            }
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func rollingNumber(_ value: Double, size: CGFloat, decimals: Int = 1) -> some View {
        Text(SpeedTest.formatNumber(value, decimals: decimals))
            .font(.system(size: size, weight: .semibold))
            .fontDesign(.rounded)
            .monospacedDigit()
            .contentTransition(.numericText(value: value))
            .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: value)
    }

    private func labeled(_ title: String, _ help: String, _ value: (some View)?, unit: String) -> some View {
        HStack(spacing: 6) {
            HStack(spacing: 3) {
                Text(title).font(.system(size: 14)).foregroundStyle(Theme.secondaryInk)
                InfoButton(term: title, text: help)
            }
            if let value {
                value
                Text(unit).font(.system(size: 14)).foregroundStyle(Theme.secondaryInk)
            } else {
                Text("measuring").font(.system(size: 14)).foregroundStyle(Theme.secondaryInk)
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// Mean of the non-nil values; nil when there are none.
    nonisolated static func average(_ values: [Double?]) -> Double? {
        let present = values.compactMap { $0 }
        return present.isEmpty ? nil : present.reduce(0, +) / Double(present.count)
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Actions sit above the panels, never inside the results.
            HStack {
                Text("History").font(.system(size: 20, weight: .semibold))
                Spacer()
                Button("Clear History", action: model.clearHistory).buttonStyle(.bordered).controlSize(.large)
            }
            summaryCards
            if model.history.count >= 2 { chartPanel }
            resultsTable
        }
    }

    private var summaryCards: some View {
        let history = model.history
        let count = history.count == 1 ? "1 test" : "\(history.count) tests"
        let best = history.max { ($0.output.dlThroughput ?? 0) < ($1.output.dlThroughput ?? 0) }
        let latency = Self.average(history.map(\.output.baseRtt))
        return HStack(spacing: 12) {
            summaryCard("Average download", SpeedTest.formatMbps(Self.average(history.map(\.output.dlThroughput))), "Mbps", count, help: Glossary.download)
            summaryCard("Average upload", SpeedTest.formatMbps(Self.average(history.map(\.output.ulThroughput))), "Mbps", count, help: Glossary.upload)
            summaryCard("Best download", SpeedTest.formatMbps(best?.output.dlThroughput), "Mbps", best?.date.formatted(date: .abbreviated, time: .shortened) ?? "")
            summaryCard("Average latency", SpeedTest.formatNumber(latency, decimals: 1), "ms", "Idle", help: Glossary.idleLatency)
        }
    }

    private func summaryCard(_ label: String, _ value: String, _ unit: String, _ footnote: String, help: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 3) {
                Text(label).font(.system(size: 14)).foregroundStyle(Theme.secondaryInk)
                if let help { InfoButton(term: label, text: help) }
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.system(size: 28, weight: .semibold)).fontDesign(.rounded).monospacedDigit().foregroundStyle(Theme.ink)
                if value != "—" { Text(unit).font(.system(size: 15)).foregroundStyle(Theme.secondaryInk) }
            }
            Text(footnote).font(.system(size: 13)).foregroundStyle(Theme.secondaryInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .panelBackground()
        .accessibilityElement(children: .contain)
    }

    private var chartPanel: some View {
        VStack(spacing: 12) {
            HStack {
                Picker("Metric", selection: $chartMetric) {
                    ForEach(ChartMetric.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented).controlSize(.large)
                .labelsHidden()
                .fixedSize()
                Spacer()
                Text("Mbps").font(.system(size: 14)).foregroundStyle(Theme.secondaryInk)
            }
            Chart(model.history.reversed()) { result in // oldest to newest
                if let bps = chartMetric == .download ? result.output.dlThroughput : result.output.ulThroughput {
                    LineMark(x: .value("Date", result.date), y: .value("Mbps", bps / 1_000_000))
                    PointMark(x: .value("Date", result.date), y: .value("Mbps", bps / 1_000_000))
                }
            }
            .foregroundStyle(Theme.accent)
            .chartXAxis { AxisMarks { AxisGridLine(); AxisValueLabel().font(.system(size: 13)) } }
            .chartYAxis { AxisMarks { AxisGridLine(); AxisValueLabel().font(.system(size: 13)) } }
            .frame(height: 200)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .panelBackground()
    }

    private func tableHeader(_ title: String, _ help: String) -> some View {
        HStack(spacing: 3) {
            Text(title)
            InfoButton(term: title, text: help)
        }
    }

    private var resultsTable: some View {
        Grid(horizontalSpacing: 16, verticalSpacing: 0) {
            GridRow {
                Text("Date").gridColumnAlignment(.leading)
                Text("Download").gridColumnAlignment(.trailing)
                Text("Upload").gridColumnAlignment(.trailing)
                tableHeader("Responsiveness", Glossary.responsiveness).gridColumnAlignment(.trailing)
                tableHeader("Idle latency", Glossary.idleLatency).gridColumnAlignment(.trailing)
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.secondaryInk)
            .padding(.vertical, 12)
            ForEach(model.history) { result in
                Divider().gridCellColumns(5)
                GridRow {
                    Text(result.date.formatted(date: .abbreviated, time: .shortened))
                    Text("\(SpeedTest.formatMbps(result.output.dlThroughput)) Mbps").fontWeight(.semibold)
                    Text("\(SpeedTest.formatMbps(result.output.ulThroughput)) Mbps")
                    Text("\(SpeedTest.formatNumber(result.output.responsiveness)) RPM")
                    Text("\(SpeedTest.formatNumber(result.output.baseRtt, decimals: 1)) ms")
                }
                .font(.system(size: 15))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelBackground()
    }
}

private enum ChartMetric: String, CaseIterable {
    case download = "Download"
    case upload = "Upload"
}
