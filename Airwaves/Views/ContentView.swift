import SwiftUI

enum ViewMode: String, CaseIterable, Identifiable {
    case list = "List"
    case graph = "Graph"
    var id: String { rawValue }
}

struct ContentView: View {
    @State private var scanner = WiFiScannerService()
    @State private var locationManager = LocationPermissionManager()

    @State private var selectedBand: Band?
    @State private var viewMode: ViewMode = .list
    @State private var isPaused = false
    @State private var sortOrder = [KeyPathComparator(\ScannedNetwork.rssi, order: .reverse)]

    var filteredNetworks: [ScannedNetwork] {
        ScannedNetwork.filter(scanner.networks, by: selectedBand)
            .sorted(using: sortOrder)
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
                NetworkTableView(networks: filteredNetworks, sortOrder: $sortOrder)
            case .graph:
                ChannelGraphView(networks: filteredNetworks, selectedBand: selectedBand)
            }

            statusBar
        }
        .background(Theme.windowBackground)
        .toolbar {
            ToolbarItem(placement: .principal) {
                // Single-select Band Pills; nil = All
                Picker("Band", selection: $selectedBand) {
                    Text("All").tag(Band?.none)
                    ForEach(Band.allCases) { band in
                        Text(band.rawValue).tag(Optional(band))
                    }
                }
                .pickerStyle(.segmented)
            }

            ToolbarItem(placement: .primaryAction) {
                Picker("View", selection: $viewMode) {
                    ForEach(ViewMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    isPaused.toggle()
                } label: {
                    Label(isPaused ? "Resume" : "Pause", systemImage: isPaused ? "play.fill" : "pause.fill")
                        .labelStyle(.iconOnly)
                }
                .accessibilityLabel(isPaused ? "Resume auto refresh" : "Pause auto refresh")
                .help(isPaused ? "Resume auto refresh" : "Pause auto refresh")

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
        // Only prompt on first launch; requestPermission() opens System Settings when denied.
        .task {
            if locationManager.authorizationStatus == .notDetermined { locationManager.requestPermission() }
        }
        .task(id: isPaused) {
            guard !isPaused else { return }
            while !Task.isCancelled {
                await scanner.scan()
                try? await Task.sleep(for: .seconds(10))
            }
        }
        // SSIDs only appear once access is granted, so rescan right away.
        .onChange(of: locationManager.authorizationStatus) {
            Task { await scanner.scan() }
        }
    }

    private var statusBar: some View {
        HStack(spacing: 6) {
            if let error = scanner.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.warning)
            } else if let date = scanner.lastScanDate {
                Text(selectedBand == nil
                     ? "\(filteredNetworks.count) networks"
                     : "\(filteredNetworks.count) of \(scanner.networks.count) networks")
                Text("·")
                Text("Updated \(date, style: .relative) ago")
                Text("·")
                Text(isPaused ? "Auto refresh paused" : "Auto refresh every 10 s")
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
}
