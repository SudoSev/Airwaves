import SwiftUI

@MainActor @Observable
final class InternetCheckModel {
    private(set) var results: [StepID: StepResult] = [:]
    private(set) var isRunning = false
    private(set) var checkedAt: Date?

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
    }
}

struct InternetCheckView: View {
    let model: InternetCheckModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                verdictCard
                stepsCard
                Text("Contacts your router, Cloudflare (1.1.1.1), Google (8.8.8.8) and Apple (apple.com). Nothing is stored or shared.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .padding(20)
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.windowBackground)
        // Unstructured so leaving the tab does not cancel a running check.
        .onAppear {
            if model.checkedAt == nil && !model.isRunning { Task { await model.run() } }
        }
    }

    private var verdictCard: some View {
        HStack(alignment: .top, spacing: 14) {
            if let verdict = model.verdict {
                Image(systemName: verdict.symbol)
                    .font(.system(size: 34))
                    .foregroundStyle(color(for: verdict.tone))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(verdict.title).font(.system(size: 24, weight: .semibold)).foregroundStyle(color(for: verdict.tone))
                    Text(verdict.explanation).font(.system(size: 15))
                    if let checkedAt = model.checkedAt {
                        Text("Checked \(Text(checkedAt, style: .relative)) ago").font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                }
            } else {
                Image(systemName: "clock").font(.system(size: 34)).foregroundStyle(.secondary).accessibilityHidden(true)
                Text("Checking your connection").font(.system(size: 24, weight: .semibold))
            }
            Spacer(minLength: 12)
            Button("Run Again") { Task { await model.run() } }
                .buttonStyle(.borderedProminent)
                .disabled(model.isRunning)
        }
        .card()
    }

    private var stepsCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(StepID.allCases.enumerated()), id: \.element) { index, id in
                if index > 0 { Divider() }
                row(id, model.results[id])
            }
        }
        .card(padding: 0)
    }

    private func row(_ id: StepID, _ result: StepResult?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol(result?.status)).foregroundStyle(color(result?.status)).frame(width: 22)
                .accessibilityLabel(label(result?.status))
            VStack(alignment: .leading, spacing: 2) {
                Text(id.title).font(.system(size: 15, weight: .medium))
                if let result { Text(result.detail).font(.system(size: 15)).foregroundStyle(.secondary) }
            }
            Spacer()
            if let result, result.status != .skipped {
                Text("\(result.durationMs) ms").font(.system(size: 15, design: .monospaced)).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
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
        case .skipped, nil: .secondary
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

private extension View {
    func card(padding: CGFloat = 16) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border))
    }
}
