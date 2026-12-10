import SwiftUI

@MainActor @Observable
final class SpeedTestModel {
    enum State {
        case idle
        case running(since: Date)
        case result(SpeedTestResult)
        case failed
    }

    private(set) var state = State.idle
    private(set) var history = SpeedTestHistory.load()
    private var task: Task<Void, Never>?

    func start() {
        state = .running(since: .now)
        task = Task {
            let output = await SpeedTest.run()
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
    }

    func clearHistory() {
        history = []
        SpeedTestHistory.save([])
    }
}

struct SpeedTestView: View {
    let model: SpeedTestModel

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                if !model.history.isEmpty {
                    historySection
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .panelBackground()
                        .padding(20)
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
        if case .result(let result) = model.state {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    tile("Download", SpeedTest.formatMbps(result.output.dlThroughput), unit: "Mbps")
                    tile("Upload", SpeedTest.formatMbps(result.output.ulThroughput), unit: "Mbps")
                    tile("Responsiveness", SpeedTest.formatNumber(result.output.responsiveness), unit: "RPM")
                }
                (Text("Idle latency \(SpeedTest.formatNumber(result.output.baseRtt, decimals: 1)) ms · Tested ")
                    + Text(result.date, style: .relative)
                    + Text(" ago" + (result.output.interfaceName.map { " over \($0)" } ?? "")))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondaryInk)
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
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

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("History").font(.headline)
                Spacer()
                Button("Clear History", action: model.clearHistory)
            }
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
    }

    private func tile(_ title: String, _ value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12)).foregroundStyle(Theme.secondaryInk)
            Text(value).font(.system(size: 34, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.ink)
            Text(unit).font(.system(size: 12)).foregroundStyle(Theme.secondaryInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) \(value) \(unit)")
    }
}
