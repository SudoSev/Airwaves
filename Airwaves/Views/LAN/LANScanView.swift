import AppKit
import SwiftUI

struct LANScanView: View {
    let model: LANScanModel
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
        VStack(spacing: 0) {
            content
        }
        .background(Theme.windowBackground)
    }

    private var content: some View {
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
                    HStack {
                        Text("Devices").font(.system(size: 20, weight: .semibold))
                        Spacer()
                        SearchField(prompt: "Search devices", text: $search)
                    }
                    .padding([.horizontal, .top], 20)
                    deviceTable
                        .overlay {
                            if model.devices.isEmpty && !isScanning {
                                ContentUnavailableView("No devices yet", systemImage: "desktopcomputer", description: Text("Click Scan to find devices on your Wi-Fi."))
                            }
                        }
                        .scrollContentBackground(.hidden)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .panelBackground()
                        .padding(20)
                }
            }
        }
    }

    private var isScanning: Bool { model.phase == .scanning }

    private var isDone: Bool { !isScanning && model.lastScan != nil }

    private var header: some View {
        let count = model.devices.count
        return SkyHeader(
            tier: isDone ? .good : nil,
            headline: isScanning ? "Looking for devices..." : isDone ? "\(count) \(count == 1 ? "device" : "devices") on your network." : "See what's on your network.",
            sentence: isDone ? "Including this Mac and your router." : "Scan to list the devices connected to your Wi-Fi."
        ) {
            if isScanning {
                let total = model.subnet?.hosts.count ?? 0
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: Double(model.probed), total: Double(max(total, 1))).tint(.white)
                    Text("Probed \(model.probed) of \(total)")
                        .font(.system(size: 12, design: .monospaced))
                        .monospacedDigit()
                }
            }
            Button(isScanning ? "Stop" : "Scan") {
                if isScanning { model.stop() } else { model.scan() }
            }
            .buttonStyle(SkyButtonStyle())
        } panel: {
            Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 16) {
                GridRow {
                    field("Router IP", Glossary.routerIP, model.router)
                    field("This Mac IP", Glossary.macIP, model.ownIP)
                }
                GridRow {
                    field("Subnet", Glossary.subnet, model.subnet?.cidr)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Last scan").font(.system(size: 14)).foregroundStyle(Theme.secondaryInk)
                        if let date = model.lastScan {
                            Text("\(date, style: .relative) ago").font(.system(size: 17))
                        } else {
                            Text("—").font(.system(size: 17))
                        }
                    }
                }
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private func field(_ label: String, _ help: String, _ value: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 3) {
                Text(label).font(.system(size: 14)).foregroundStyle(Theme.secondaryInk)
                InfoButton(term: label, text: help)
            }
            Text(value ?? "—").font(.system(size: 17, design: .monospaced)).textSelection(.enabled)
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
                        TagChip(tag: tag)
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
                Text(device.mac.isEmpty ? "—" : device.mac).font(.system(size: 15, design: .monospaced)).cell()
            }
            .width(min: 140, ideal: 160)

            TableColumn("Latency", value: \.latencySort) { device in
                Text(device.latencyMs.map { String(format: "%.1f ms", $0) } ?? "—")
                    .font(.system(size: 15, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .cell()
            }
            .width(min: 80, ideal: 90)
        }
        .alternatingRowBackgrounds(model.devices.isEmpty ? .disabled : .enabled)
        .contextMenu(forSelectionType: LANDevice.ID.self) { ids in
            let picked = model.devices.filter { ids.contains($0.id) }
            Button("Copy IP") { copy(picked.map(\.ip)) }.disabled(picked.isEmpty)
            Button("Copy MAC") { copy(picked.map(\.mac).filter { !$0.isEmpty }) }
                .disabled(picked.allSatisfy { $0.mac.isEmpty })
        }
    }

    private func copy(_ lines: [String]) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
    }
}

private struct TagChip: View {
    let tag: String
    @State private var isShowing = false

    var body: some View {
        let chip = Text(tag)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Theme.border, in: Capsule())
        if tag == LANScan.privateAddressTag {
            Button { isShowing.toggle() } label: { chip }
                .buttonStyle(.plain)
                .accessibilityHint("Explains private addresses")
                .popover(isPresented: $isShowing, arrowEdge: .bottom) {
                    Text(Glossary.privateAddress)
                        .font(.system(size: 14))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(width: 280, alignment: .leading)
                        .padding(14)
                }
        } else {
            chip
        }
    }
}

private extension View {
    /// Matches the Wi-Fi table: 15pt type and ~40pt rows.
    func cell() -> some View {
        font(.system(size: 15)).padding(.vertical, 9)
    }
}
