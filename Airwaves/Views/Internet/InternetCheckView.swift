import SwiftUI

struct InternetCheckView: View {
    let model: InternetCheckModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !model.history.isEmpty { historySection }
                    Text("What to try").font(.system(size: 20, weight: .semibold)).padding(.top, model.history.isEmpty ? 0 : 10)
                    tips
                }
                .padding(20)
            }
            footer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.windowBackground)
    }

    private var reportMenu: some View {
        Menu("Create Report") {
            Button("Save as PDF...") { report.map(ProviderReport.savePDF) }
            Button("Copy as Text") { report.map(ProviderReport.copy) }
        }
        .menuStyle(.button)
        .buttonStyle(SkyButtonStyle())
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
                    reportMenu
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

    // Actions sit above the panels, never inside the results.
    private var historySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("History").font(.system(size: 20, weight: .semibold))
                Spacer()
                Button("Clear History", action: model.clearHistory).buttonStyle(.bordered).controlSize(.large)
            }
            HStack {
                HStack(spacing: 6) {
                    ForEach(model.history.reversed()) { record in // oldest to newest
                        Circle().fill(color(for: record.verdict.tone)).frame(width: 16, height: 16)
                            .help("\(record.verdict.title), \(record.date.formatted(date: .abbreviated, time: .shortened))")
                    }
                }
                .accessibilityHidden(true)
                Spacer()
                HStack(spacing: 14) {
                    legend("Online", .good)
                    legend("Slow", .caution)
                    legend("Problem", .bad)
                }
            }
            historyTable
        }
    }

    private func legend(_ title: String, _ tone: VerdictTone) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color(for: tone)).frame(width: 9, height: 9)
            Text(title)
        }
        .font(.system(size: 13))
        .foregroundStyle(Theme.secondaryInk)
    }

    private var historyTable: some View {
        Grid(horizontalSpacing: 16, verticalSpacing: 0) {
            GridRow {
                Text("Date")
                Text("Result")
                Text(StepID.router.title)
                Text(StepID.internet.title)
            }
            .gridColumnAlignment(.leading)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.secondaryInk)
            .padding(.vertical, 12)
            ForEach(model.history) { record in
                let steps = Dictionary(uniqueKeysWithValues: record.results.map { ($0.id, $0.detail) })
                Divider().gridCellColumns(4)
                GridRow {
                    Text(record.date.formatted(date: .abbreviated, time: .shortened))
                    HStack(spacing: 8) {
                        Circle().fill(color(for: record.verdict.tone)).frame(width: 9, height: 9)
                        Text(record.verdict.title)
                    }
                    Text(steps[.router] ?? "—")
                    Text(steps[.internet] ?? "—")
                }
                .font(.system(size: 15))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelBackground()
    }

    private static let tips = [
        ("Restart your router", "Unplug it for 30 seconds, plug it back in, then wait two minutes."),
        ("Move closer to the router", "Walls and floors weaken Wi-Fi."),
        ("Check the cables", "Make sure the cable between the modem and router is snug at both ends."),
        ("Try another device", "If your phone is offline too, the problem is your network or provider, not this Mac."),
        ("Contact your provider", "Use Create Report to share these results with their support team."),
    ]

    private var tips: some View {
        HStack(alignment: .top, spacing: 12) {
            ForEach(Array(Self.tips.enumerated()), id: \.offset) { index, tip in
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(index + 1)").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.accent)
                    Text(tip.0).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                    Text(tip.1).font(.system(size: 14)).foregroundStyle(Theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(14)
                .panelBackground()
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var footer: some View {
        Text("Airwaves contacted your router, Cloudflare, Google and Apple to run this check. Results stay on this Mac.")
            .font(.system(size: 12))
            .foregroundStyle(Theme.secondaryInk)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.vertical, 8)
            .background(Theme.cardBackground)
            .overlay(alignment: .top) { Rectangle().fill(Theme.border).frame(height: 1) }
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
