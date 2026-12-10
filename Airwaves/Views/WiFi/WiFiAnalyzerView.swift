import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum ViewMode: String, CaseIterable, Identifiable {
    case list = "List"
    case channels = "Channels"
    case signal = "Signal"
    var id: String { rawValue }
}

private extension View {
    /// `toolbar(removing:)` needs macOS 15; on 14 the window title stays visible.
    @ViewBuilder func hidingToolbarTitle() -> some View {
        if #available(macOS 15, *) { toolbar(removing: .title) } else { self }
    }
}

struct WiFiAnalyzerView: View {
    let scanner: WiFiScannerService
    let locationManager: LocationPermissionManager

    @State private var selectedBand: Band?
    @State private var viewMode: ViewMode = .list
    @State private var search = ""
    @State private var exportError: String?
    @State private var sortOrder = [KeyPathComparator(\TrackedNetwork.network.rssi, order: .reverse)]
    @AppStorage(WiFiSettings.scanIntervalKey) private var scanInterval = WiFiSettings.defaultScanInterval

    /// Graphs show one band at a time, so "All" falls back to 2.4 GHz outside the list.
    var graphBand: Band { selectedBand ?? .ghz2_4 }

    var filteredNetworks: [TrackedNetwork] {
        TrackedNetwork.filter(scanner.trackedNetworks, band: viewMode == .list ? selectedBand : graphBand, search: search)
            .sorted(using: sortOrder)
    }

    /// Only networks ticked in the table's "Show" column appear in graphs.
    var graphNetworks: [TrackedNetwork] {
        filteredNetworks.filter { scanner.isShownInGraphs($0.id) }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Permission warning banner if SSIDs are hidden
            if !locationManager.isAuthorized {
                HStack(spacing: 10) {
                    Image(systemName: "location.slash.fill")
                        .foregroundStyle(Theme.warning)
                    Text("Location access is off, so macOS hides network names.")
                    Spacer()
                    Button("Allow Location") { locationManager.requestPermission() }
                }
                .padding(12)
                .background(Theme.bannerBackground, in: RoundedRectangle(cornerRadius: 10))
                .padding(.horizontal, 16)
                .padding(.top, 12)
            }

            // Main View Switcher
            switch viewMode {
            case .list:
                NetworkTableView(scanner: scanner, networks: filteredNetworks, sortOrder: $sortOrder)
            case .channels:
                ChannelGraphView(
                    networks: graphNetworks.map(\.network),
                    selectedBand: graphBand,
                    inactiveIDs: Set(graphNetworks.filter { !$0.isActive }.map(\.id))
                )
            case .signal:
                SignalGraphView(networks: graphNetworks, selectedBand: graphBand, now: scanner.lastScanDate ?? .now)
            }

            statusBar
        }
        .background(Theme.windowBackground)
        .searchable(text: $search, prompt: "SSID, BSSID, security, mode")
        .hidingToolbarTitle()
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Text("Wi-Fi Analyzer").font(.headline)
                SegmentedControl(title: "View", options: ViewMode.allCases, label: \.rawValue, selection: $viewMode)

                if viewMode == .list {
                    SegmentedControl(title: "Band", options: [Band?.none] + Band.allCases.map(Optional.some), label: { $0?.rawValue ?? "All" }, selection: $selectedBand)
                } else {
                    SegmentedControl(title: "Band", options: Band.allCases, label: \.rawValue, selection: Binding(get: { graphBand }, set: { selectedBand = $0 }))
                }
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button("Export CSV", systemImage: "square.and.arrow.up", action: exportCSV)
                    .help("Export all tracked networks as CSV")
                    .disabled(scanner.tracked.isEmpty)

                Button {
                    scanner.isPaused.toggle()
                } label: {
                    Label(scanner.isPaused ? "Resume" : "Pause", systemImage: scanner.isPaused ? "play.fill" : "pause.fill")
                        .labelStyle(.iconOnly)
                }
                .accessibilityLabel(scanner.isPaused ? "Resume auto refresh" : "Pause auto refresh")
                .help(scanner.isPaused ? "Resume auto refresh" : "Pause auto refresh")

                Button {
                    Task { await scanner.scan() }
                } label: {
                    HStack(spacing: 6) {
                        if scanner.isScanning {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text("Scan")
                    }
                }
                .buttonStyle(.borderedProminent)
                .help("Scan now")
                .disabled(scanner.isScanning)
            }
        }
    }

    private var statusBar: some View {
        HStack(spacing: 6) {
            if let error = exportError ?? scanner.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.warning)
            } else if let date = scanner.lastScanDate {
                let activeCount = filteredNetworks.filter(\.isActive).count
                Text(filteredNetworks.count == scanner.tracked.count
                     ? "\(filteredNetworks.count) networks (\(activeCount) active)"
                     : "\(filteredNetworks.count) of \(scanner.tracked.count) networks (\(activeCount) active)")
                Text("·")
                Text("Updated \(date, style: .relative) ago")
                Text("·")
                Text(scanner.isPaused ? "Auto refresh paused" : "Auto refresh every \(scanInterval) s")
            } else {
                Text("Scanning…")
            }
            Spacer()
        }
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Theme.cardBackground)
        .overlay(alignment: .top) { Rectangle().fill(Theme.border).frame(height: 1) }
    }

    private func exportCSV() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "airwaves-networks.csv"
        panel.allowedContentTypes = [.commaSeparatedText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let csv = WiFiCSV.make(scanner.trackedNetworks.sorted(using: sortOrder))
            try csv.write(to: url, atomically: true, encoding: .utf8)
            exportError = nil
        } catch {
            exportError = "Export failed: \(error.localizedDescription)"
        }
    }
}
