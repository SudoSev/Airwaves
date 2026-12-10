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
    @State private var model = SpeedTestModel()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                card { content }
                if !model.history.isEmpty { card { historySection } }
            }
            .padding(20)
        }
        .background(Theme.windowBackground)
    }

    @ViewBuilder private var content: some View {
        switch model.state {
        case .idle:
            VStack(alignment: .leading, spacing: 12) {
                Button("Start Test", action: model.start).buttonStyle(.borderedProminent)
                Text("Measures download, upload and responsiveness using Apple's test servers. Uses some data on your plan.")
                    .foregroundStyle(.secondary)
            }
        case .running(let since):
            HStack {
                // Updates once per second; no animation.
                TimelineView(.periodic(from: since, by: 1)) { context in
                    Text("Testing… \(Int(context.date.timeIntervalSince(since))) s")
                        .monospacedDigit()
                }
                Spacer()
                Button("Stop", action: model.stop)
            }
        case .result(let result):
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    tile("Download", SpeedTest.formatMbps(result.output.dlThroughput), unit: "Mbps")
                    tile("Upload", SpeedTest.formatMbps(result.output.ulThroughput), unit: "Mbps")
                    tile("Responsiveness", SpeedTest.formatNumber(result.output.responsiveness), unit: "RPM")
                }
                HStack {
                    Text("Idle latency \(SpeedTest.formatNumber(result.output.baseRtt, decimals: 1)) ms")
                        .monospacedDigit()
                    Spacer()
                    (Text("Tested ") + Text(result.date, style: .relative) + Text(" ago" + (result.output.interfaceName.map { " over \($0)" } ?? "")))
                        .foregroundStyle(.secondary)
                }
                Button("Run Again", action: model.start).buttonStyle(.borderedProminent)
            }
        case .failed:
            VStack(alignment: .leading, spacing: 12) {
                Label("The test could not complete. Check your internet connection.", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(Theme.warning)
                Button("Try Again", action: model.start).buttonStyle(.borderedProminent)
            }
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
        VStack(alignment: .leading, spacing: 4) {
            Text(title).foregroundStyle(.secondary)
            Text(value).font(.system(size: 34, weight: .semibold, design: .monospaced))
            Text(unit).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) \(value) \(unit)")
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border))
    }
}
