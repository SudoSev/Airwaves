import SwiftUI

@MainActor @Observable
final class InternetCheckModel {
    private(set) var results: [StepID: StepResult] = [:]
    private(set) var isRunning = false
    private(set) var checkedAt: Date?

    private struct Record: Codable {
        let date: Date
        let results: [StepResult]
    }
    private static let file = "internet-checks.json"
    private static let limit = 20

    init() {
        let saved: [Record] = ResultStore.load(Self.file)
        guard let latest = saved.first else { return }
        results = Dictionary(uniqueKeysWithValues: latest.results.map { ($0.id, $0) })
        checkedAt = latest.date
    }

    var verdict: InternetVerdict? {
        isRunning || checkedAt == nil ? nil : InternetVerdict(steps: StepID.allCases.compactMap { results[$0] })
    }

    func run() async {
        guard !isRunning else { return }
        isRunning = true
        results = [:]
        let final = await InternetCheckRunner.run { self.results[$0.id] = $0 }
        results = Dictionary(uniqueKeysWithValues: final.map { ($0.id, $0) })
        checkedAt = .now
        isRunning = false
        let history: [Record] = ResultStore.load(Self.file)
        ResultStore.save(Array(([Record(date: .now, results: final)] + history).prefix(Self.limit)), to: Self.file)
    }
}

struct InternetCheckView: View {
    let model: InternetCheckModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenBar(title: "Internet Check") {
                reportMenu
            }
            header
            Text("Contacts your router, Cloudflare (1.1.1.1), Google (8.8.8.8) and Apple (apple.com). Nothing is stored or shared.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondaryInk)
                .padding(20)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.windowBackground)
    }

    private var reportMenu: some View {
        let report = model.verdict.flatMap { verdict in
            model.checkedAt.map {
                ProviderReport.text(date: $0, verdict: verdict, steps: Array(model.results.values), speedTests: SpeedTestHistory.load())
            }
        }
        return Menu("Create Report") {
            Button("Save as PDF...") { report.map(ProviderReport.savePDF) }
            Button("Copy as Text") { report.map(ProviderReport.copy) }
        }
        .fixedSize()
        .disabled(report == nil)
    }

    private var header: some View {
        let verdict = model.verdict
        return SkyHeader(
            tier: verdict.map { $0.tone.tier },
            headline: verdict?.title ?? (model.isRunning ? "Checking your connection..." : "Is your internet working?"),
            sentence: verdict?.explanation ?? "Tests your router, internet and DNS."
        ) {
            // Unstructured Tasks so leaving the tab does not cancel a running check.
            if model.checkedAt == nil && !model.isRunning {
                Button("Start Check") { Task { await model.run() } }.buttonStyle(SkyButtonStyle())
            } else if let checkedAt = model.checkedAt, !model.isRunning {
                HStack(spacing: 12) {
                    Button("Run Again") { Task { await model.run() } }.buttonStyle(SkyButtonStyle())
                    Text("Checked \(Text(checkedAt, style: .relative)) ago").font(.system(size: 12))
                }
            }
        } panel: {
            VStack(spacing: 10) {
                ForEach(StepID.allCases, id: \.self) { row($0, model.results[$0]) }
            }
            .padding(.horizontal, 20)
            .frame(maxHeight: .infinity)
        }
    }

    private func row(_ id: StepID, _ result: StepResult?) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol(result?.status)).foregroundStyle(color(result?.status)).frame(width: 18)
                .symbolEffect(.bounce, options: .nonRepeating, value: reduceMotion ? nil : result?.status)
                .accessibilityLabel(label(result?.status))
            Text(id.title).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.ink)
            Spacer(minLength: 8)
            if let result { Text(result.detail).font(.system(size: 12)).foregroundStyle(Theme.secondaryInk).lineLimit(1) }
        }
        .accessibilityElement(children: .combine)
    }

    private func symbol(_ status: StepStatus?) -> String {
        switch status {
        case .pass: "checkmark.circle.fill"
        case .warn: "exclamationmark.triangle.fill"
        case .fail: "xmark.circle.fill"
        case .skipped: "minus.circle"
        case nil: "clock"
        }
    }

    private func label(_ status: StepStatus?) -> String {
        switch status {
        case .pass: "Passed"
        case .warn: "Warning"
        case .fail: "Failed"
        case .skipped: "Skipped"
        case nil: "Waiting"
        }
    }

    private func color(_ status: StepStatus?) -> Color {
        switch status {
        case .pass: color(for: .good)
        case .warn: color(for: .caution)
        case .fail: color(for: .bad)
        case .skipped, nil: Theme.secondaryInk
        }
    }

    private func color(for tone: VerdictTone) -> Color {
        switch tone {
        case .good: Theme.signalColor(for: -50)
        case .caution: Theme.signalColor(for: -70)
        case .bad: Theme.signalColor(for: -90)
        }
    }
}

private extension VerdictTone {
    var tier: SignalTier {
        switch self {
        case .good: .good
        case .caution: .fair
        case .bad: .weak
        }
    }
}
