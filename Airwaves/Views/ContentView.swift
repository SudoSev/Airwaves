import SwiftUI

enum ViewMode: String, CaseIterable, Identifiable {
    case list = "List"
    case graph = "Channel Graph"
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
                HStack {
                    Image(systemName: "location.slash.fill")
                    Text("Location access is off, so macOS hides network names.")
                    Spacer()
                    Button("Grant Access") { locationManager.requestPermission() }
                }
                .padding(10)
                .background(Color.orange.opacity(0.15))
            }

            // Main View Switcher
            switch viewMode {
            case .list:
                NetworkTableView(networks: filteredNetworks, sortOrder: $sortOrder)
            case .graph:
                ChannelGraphView(networks: filteredNetworks, selectedBand: selectedBand)
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                // Single-select Band Pills; nil = All
                Picker("Band", selection: $selectedBand) {
                    Text("All").tag(Band?.none)
                    ForEach(Band.allCases) { band in
                        Text(band.rawValue).tag(Optional(band))
                    }
                }
                .pickerStyle(.segmented)
            }

            ToolbarItem(placement: .principal) {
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
                }
                .help(isPaused ? "Resume auto refresh" : "Pause auto refresh")

                Button {
                    Task { await scanner.scan() }
                } label: {
                    if scanner.isScanning {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("Scan", systemImage: "arrow.clockwise")
                    }
                }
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
}
