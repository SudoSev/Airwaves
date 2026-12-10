import Charts
import SwiftUI

@MainActor @Observable
final class SpeedTestModel {
    enum State {
        case idle
        case running(since: Date)
        case result(SpeedTestResult)
        case failed
    }

    private(set) var state: State
    private(set) var history: [SpeedTestResult]
    /// Mbps, updated while a test runs.
    private(set) var liveDownload = 0.0
    private(set) var liveUpload = 0.0
    private var task: Task<Void, Never>?

    init() {
        let history = SpeedTestHistory.load()
        self.history = history
        state = history.first.map(State.result) ?? .idle
    }

    func start() {
        state = .running(since: .now)
        liveDownload = 0
        liveUpload = 0
        task = Task {
            let output = await SpeedTest.run { [self] download, upload in
                liveDownload = download
                liveUpload = upload
            }
            guard !Task.isCancelled else { return } // Stop already reset the state
            guard let output else { state = .failed; return }
            let result = SpeedTestResult(date: .now, output: output)
            history = SpeedTestHistory.trimmed([result] + history)
            SpeedTestHistory.save(history)
            state = .result(result)
        }
    }

    func stop() {
        task?.cancel()
        state = .idle
        liveDownload = 0
        liveUpload = 0
    }

    func clearHistory() {
        history = []
        SpeedTestHistory.save([])
    }
}

struct SpeedTestView: View {
    let model: SpeedTestModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                    rollingNumber(download, size: 34)
                    Text("Mbps").font(.system(size: 12)).foregroundStyle(Theme.secondaryInk)
                    Text("Download").font(.system(size: 12)).foregroundStyle(Theme.secondaryInk)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Download \(SpeedTest.formatNumber(download, decimals: 1)) Mbps")
            }
            HStack(spacing: 28) {
                labeled("Upload", rollingNumber(upload, size: 15), unit: "Mbps")
                labeled("Responsiveness", responsiveness.map { rollingNumber($0, size: 15, decimals: 0) }, unit: "RPM")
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

    private func labeled(_ title: String, _ value: (some View)?, unit: String) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 12)).foregroundStyle(Theme.secondaryInk)
            if let value {
                value
                Text(unit).font(.system(size: 12)).foregroundStyle(Theme.secondaryInk)
            } else {
                Text("measuring").font(.system(size: 12)).foregroundStyle(Theme.secondaryInk)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Actions sit above the panel, never inside the results.
            HStack {
                Text("History").font(.headline)
                Spacer()
                Button("Clear History", action: model.clearHistory)
            }
            VStack(alignment: .leading, spacing: 8) {
                if model.history.count >= 2 { historyChart }
                ForEach(model.history) { result in
                HStack {
                    Text(result.date.formatted(date: .abbreviated, time: .shortened))
                    Spacer()
                    Text("Down \(SpeedTest.formatMbps(result.output.dlThroughput))  Up \(SpeedTest.formatMbps(result.output.ulThroughput)) Mbps  \(SpeedTest.formatNumber(result.output.responsiveness)) RPM  \(SpeedTest.formatNumber(result.output.baseRtt, decimals: 1)) ms")
                        .monospacedDigit()
                }
                .font(.callout)
                .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .panelBackground()
        }
    }

    private var historyChart: some View {
        let results = model.history.reversed() as [SpeedTestResult] // oldest to newest
        return Chart {
            ForEach(results) { result in
                series("Download", result.date, (result.output.dlThroughput ?? 0) / 1_000_000)
            }
            ForEach(results) { result in
                series("Upload", result.date, (result.output.ulThroughput ?? 0) / 1_000_000)
            }
        }
        .chartForegroundStyleScale(["Download": Theme.accent, "Upload": Theme.secondaryInk])
        .chartLegend(position: .top, alignment: .trailing)
        .chartYAxisLabel("Mbps")
        .frame(height: 110)
        .padding(.bottom, 8)
    }

    @ChartContentBuilder
    private func series(_ name: String, _ date: Date, _ mbps: Double) -> some ChartContent {
        LineMark(x: .value("Date", date), y: .value("Mbps", mbps), series: .value("Series", name))
            .foregroundStyle(by: .value("Series", name))
            .opacity(name == "Upload" ? 0.6 : 1)
        PointMark(x: .value("Date", date), y: .value("Mbps", mbps))
            .foregroundStyle(by: .value("Series", name))
            .opacity(name == "Upload" ? 0.6 : 1)
    }
}
