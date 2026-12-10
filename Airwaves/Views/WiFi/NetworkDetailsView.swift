import Charts
import SwiftUI

struct NetworkDetailsView: View {
    let network: TrackedNetwork
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(network.network.ssid)
                .font(.system(size: 20, weight: .bold))

            HStack(alignment: .top, spacing: 24) {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                    ForEach(network.detailFields, id: \.label) { field in
                        GridRow {
                            Text(field.label).foregroundStyle(.secondary)
                            Text(field.value)
                                .font(.system(size: 14, design: .monospaced))
                                .textSelection(.enabled)
                        }
                    }
                }
                .fixedSize()

                Chart(network.samples, id: \.date) { sample in
                    LineMark(x: .value("Time", sample.date), y: .value("Signal", sample.rssi))
                        .foregroundStyle(Theme.networkColor(for: network.network))
                }
                .chartYScale(domain: -100 ... -20)
                .chartYAxis {
                    AxisMarks(position: .leading, values: [-90, -70, -50, -30])
                }
                .frame(minWidth: 280, minHeight: 200, maxHeight: 260)
            }

            Table(network.samples.reversed()) {
                TableColumn("Time") { sample in
                    Text(sample.date, format: .dateTime.hour().minute().second())
                }
                TableColumn("Signal") { sample in
                    Text("\(sample.rssi) dBm").monospacedDigit()
                }
                TableColumn("Noise") { sample in
                    Text(sample.noise != 0 ? "\(sample.noise) dBm" : "—").monospacedDigit()
                }
            }
            .frame(minHeight: 160)

            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 680, minHeight: 600)
    }
}

extension SignalSample: Identifiable {
    var id: Date { date }
}
