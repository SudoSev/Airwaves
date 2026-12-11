import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum ViewMode: String, CaseIterable, Identifiable {
    case list = "List"
    case channels = "Channels"
    case signal = "Signal"
    var id: String { rawValue }
}

struct WiFiAnalyzerView: View {
    let scanner: WiFiScannerService
    let locationManager: LocationPermissionManager

    @State private var selectedBand: Band?
    @State private var viewMode: ViewMode = .list
    @State private var search = ""
    @State private var exportError: String?
    @State private var sortOrder = [KeyPathComparator(\TrackedNetwork.network.rssi, order: .reverse)]
    @AppStorage("listMoreDetails") private var moreDetails = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(WiFiSettings.scanIntervalKey) private var scanInterval = WiFiSettings.defaultScanInterval

    /// Graphs show one band at a time, so "All" falls back to the connected band (else 2.4 GHz) outside the list.
    var graphBand: Band { selectedBand ?? health.connected?.network.band ?? .ghz2_4 }

    var filteredNetworks: [TrackedNetwork] {
        TrackedNetwork.filter(scanner.trackedNetworks, band: viewMode == .list ? selectedBand : graphBand, search: search)
            .sorted(using: sortOrder)
    }

    /// Only networks ticked in the table's "Show" column appear in graphs.
    var graphNetworks: [TrackedNetwork] {
        filteredNetworks.filter { scanner.isShownInGraphs($0.id) }
    }

    var health: WiFiHealth { WiFiHealth(tracked: scanner.trackedNetworks) }

    @ViewBuilder private var content: some View {
        switch viewMode {
        case .list:
            VStack(spacing: 12) {
                // Actions sit above the panel, never inside it.
                HStack {
                    Text("Nearby networks").font(.system(size: 18, weight: .semibold)).foregroundStyle(Theme.ink)
                    Spacer()
                    Toggle("Show all columns", isOn: $moreDetails)
                        .toggleStyle(.switch)
                        .font(.system(size: 14))
                        .help("Adds BSSID, width, mode, noise, SNR and more")
                }
                NetworkTableView(scanner: scanner, networks: filteredNetworks, moreDetails: moreDetails, sortOrder: $sortOrder)
                    .overlay { if filteredNetworks.isEmpty { emptyList } }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 16)
        case .channels:
            ChannelGraphView(
                networks: graphNetworks.filter(\.isActive).map(\.network),
                allNetworks: scanner.trackedNetworks.filter { $0.isActive && !$0.network.isHidden }.map(\.network),
                health: health,
                selectedBand: graphBand
            )
        case .signal:
            SignalGraphView(networks: graphNetworks, selectedBand: graphBand, now: scanner.lastScanDate ?? .now)
    }
    }

    @ViewBuilder private var emptyList: some View {
        let query = search.trimmingCharacters(in: .whitespaces)
        if scanner.lastScanDate == nil {
            ContentUnavailableView("Scanning nearby networks", systemImage: "wifi")
        } else if !query.isEmpty {
            ContentUnavailableView.search(text: query)
        } else {
            ContentUnavailableView("No networks found", systemImage: "wifi.slash",
                                   description: Text("Check that Wi-Fi is on, or choose All bands."))
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            SkyHeaderView(
                health: health,
                // macOS can report access as granted yet still withhold every name (seen after re-signing the app).
                isLocationAuthorized: locationManager.isAuthorized
                    && !(!scanner.tracked.isEmpty && scanner.trackedNetworks.allSatisfy(\.network.isHidden)),
                now: scanner.lastScanDate ?? .now,
                requestLocation: locationManager.requestPermission
            )

            ScreenBar(title: "Wi-Fi Analyzer") {
                SegmentedControl(title: "View", options: ViewMode.allCases, label: \.rawValue, selection: $viewMode)

                if viewMode == .list {
                    SegmentedControl(title: "Band", options: [Band?.none] + Band.allCases.map(Optional.some), label: { $0?.rawValue ?? "All" }, selection: $selectedBand)
                } else {
                    SegmentedControl(title: "Band", options: Band.allCases, label: \.rawValue, selection: Binding(get: { graphBand }, set: { selectedBand = $0 }))
                }
            } trailing: {
                Button("Export CSV", systemImage: "square.and.arrow.up", action: exportCSV)
                    .buttonStyle(.bordered)
                    .labelStyle(.iconOnly)
                    .help("Export all tracked networks as CSV")
                    .disabled(scanner.tracked.isEmpty)

                Button {
                    scanner.isPaused.toggle()
                } label: {
                    Image(systemName: scanner.isPaused ? "play.fill" : "pause.fill")
                        .foregroundStyle(scanner.isPaused ? Theme.go : Theme.stop)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel(scanner.isPaused ? "Resume auto refresh" : "Pause auto refresh")
                .help(scanner.isPaused ? "Resume auto refresh" : "Pause auto refresh")

                Button {
                    Task { await scanner.scan() }
                } label: {
                    HStack(spacing: 6) {
                        if scanner.isScanning {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise").foregroundStyle(Theme.go)
                                .symbolEffect(.bounce, options: .nonRepeating, value: reduceMotion ? nil : scanner.lastScanDate)
                        }
                        Text("Scan")
                    }
                }
                .buttonStyle(.borderedProminent)
                .help("Scan now")
                .disabled(scanner.isScanning)

                SearchField(prompt: "SSID, BSSID, security, mode", text: $search)
            }

            // Changing the id swaps the content, so the transition crossfades view mode and band switches.
            ZStack {
                content
                    .id("\(viewMode.rawValue)-\(viewMode == .list ? selectedBand?.rawValue ?? "" : graphBand.rawValue)")
                    .transition(.opacity)
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: viewMode)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: selectedBand)

            statusBar
        }
        .background(Theme.windowBackground)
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
        .foregroundStyle(Theme.secondaryInk)
        .padding(.horizontal, 28)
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
