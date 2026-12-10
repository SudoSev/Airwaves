import SwiftUI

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
                .font(.system(size: 14))
                .foregroundStyle(Theme.secondaryInk)
                .padding(20)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.windowBackground)
    }

    private var reportMenu: some View {
        Menu("Create Report") {
            Button("Save as PDF...") { report.map(ProviderReport.savePDF) }
            Button("Copy as Text") { report.map(ProviderReport.copy) }
        }
        .fixedSize()
        .disabled(model.verdict == nil)
    }

    private var report: String? {
        guard let verdict = model.verdict, let checkedAt = model.checkedAt else { return nil }
        return ProviderReport.text(date: checkedAt, verdict: verdict, steps: Array(model.results.values), speedTests: SpeedTestHistory.load())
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
                    Text("Checked \(Text(checkedAt, style: .relative)) ago").font(.system(size: 14))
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
            Text(id.title).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
            InfoButton(term: id.title, text: id.explanation)
            Spacer(minLength: 8)
            if let result { Text(result.detail).font(.system(size: 15)).foregroundStyle(Theme.secondaryInk).lineLimit(1) }
        }
        .accessibilityElement(children: .contain)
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
