import AppKit
import SwiftUI

struct LANScanView: View {
    private let model = LANScanModel.shared
    @State private var sortOrder = [KeyPathComparator(\LANDevice.ipSortKey)]
    @State private var selection = Set<LANDevice.ID>()
    @State private var search = ""

    private var visibleDevices: [LANDevice] {
        let query = search.trimmingCharacters(in: .whitespaces)
        return model.devices
            .filter { query.isEmpty || $0.hostname.localizedCaseInsensitiveContains(query) || $0.ip.contains(query) || $0.mac.localizedCaseInsensitiveContains(query) }
            .sorted(using: sortOrder)
    }

    var body: some View {
        Group {
            if model.phase == .noNetwork {
                ContentUnavailableView {
                    Label("No Network", systemImage: "network.slash")
                } description: {
                    Text("Airwaves isn't connected to a network. Connect to Wi-Fi or Ethernet, then scan again.")
                } actions: {
                    Button("Scan") { model.scan() }
                }
            } else {
                VStack(spacing: 0) {
                    header
                    deviceTable
                    statusLine
                }
            }
        }
        .background(Theme.windowBackground)
        .searchable(text: $search, prompt: "Search devices")
        .task {
            if model.lastScan == nil && model.phase == .idle { model.scan() }
        }
    }

    private var isScanning: Bool { model.phase == .scanning }

    private var header: some View {
        VStack(spacing: 12) {
            HStack(alignment: .top, spacing: 28) {
                field("Interface", model.interface)
                field("Subnet", model.subnet?.cidr)
                field("Router", model.router)
                field("This Mac", model.ownIP)
                Spacer()
                Button(isScanning ? "Stop" : "Scan") {
                    if isScanning { model.stop() } else { model.scan() }
                }
                .buttonStyle(.borderedProminent)
            }
            if isScanning {
                let total = model.subnet?.hosts.count ?? 0
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: Double(model.probed), total: Double(max(total, 1)))
                    Text("Probed \(model.probed) of \(total)")
                        .font(.system(size: 12, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border))
        .padding(16)
    }

    private func field(_ label: String, _ value: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 12)).foregroundStyle(.secondary)
            Text(value ?? "-").font(.system(size: 15, design: .monospaced)).textSelection(.enabled)
        }
    }

    private var deviceTable: some View {
        Table(visibleDevices, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("Device", value: \.displayName) { device in
                HStack(spacing: 8) {
                    Text(device.displayName)
                        .fontWeight(.medium)
                        .foregroundStyle(device.hostname.isEmpty ? .secondary : .primary)
                    ForEach(device.tags, id: \.self) { tag in
                        Text(tag)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Theme.border, in: Capsule())
                    }
                }
                .cell()
            }
            .width(min: 200, ideal: 320)

            TableColumn("IP", value: \.ipSortKey) { device in
                Text(device.ip).font(.system(size: 15, design: .monospaced)).monospacedDigit().cell()
            }
            .width(min: 110, ideal: 130)

            TableColumn("MAC", value: \.mac) { device in
                Text(device.mac.isEmpty ? "-" : device.mac).font(.system(size: 15, design: .monospaced)).cell()
            }
            .width(min: 140, ideal: 160)

            TableColumn("Latency", value: \.latencySort) { device in
                Text(device.latencyMs.map { String(format: "%.1f ms", $0) } ?? "-")
                    .font(.system(size: 15, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .cell()
            }
            .width(min: 80, ideal: 90)
        }
        .alternatingRowBackgrounds()
        .contextMenu(forSelectionType: LANDevice.ID.self) { ids in
            let picked = model.devices.filter { ids.contains($0.id) }
            Button("Copy IP") { copy(picked.map(\.ip)) }.disabled(picked.isEmpty)
            Button("Copy MAC") { copy(picked.map(\.mac).filter { !$0.isEmpty }) }
                .disabled(picked.allSatisfy { $0.mac.isEmpty })
        }
    }

    private var statusLine: some View {
        HStack(spacing: 6) {
            if let date = model.lastScan {
                Text("\(model.devices.count) \(model.devices.count == 1 ? "device" : "devices")")
                Text("·")
                Text("Scanned \(date, style: .relative) ago")
            }
            Spacer()
        }
        .font(.system(size: 13))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func copy(_ lines: [String]) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
    }
}

private extension View {
    /// Matches the Wi-Fi table: 15pt type and ~40pt rows.
    func cell() -> some View {
        font(.system(size: 15)).padding(.vertical, 9)
    }
}
