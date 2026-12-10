import SwiftUI

enum SidebarItem: String, CaseIterable, Identifiable {
    case wifi, lan, internet, speed
    var id: String { rawValue }

    var title: String {
        switch self {
        case .wifi: "Wi-Fi Analyzer"
        case .lan: "LAN Scan"
        case .internet: "Internet Check"
        case .speed: "Speed Test"
        }
    }

    var symbol: String {
        switch self {
        case .wifi: "wifi"
        case .lan: "desktopcomputer"
        case .internet: "globe"
        case .speed: "speedometer"
        }
    }
}

struct RootView: View {
    @AppStorage("sidebarSelection") private var selection = SidebarItem.wifi
    @AppStorage("appearance") private var appearance = Appearance.system
    // Owned here so scanning continues while another tool is shown.
    @State private var scanner = WiFiScannerService()
    @State private var locationManager = LocationPermissionManager()
    @State private var lanScan = LANScanModel()
    @State private var internetCheck = InternetCheckModel()
    @State private var speedTest = SpeedTestModel()
    @AppStorage(WiFiSettings.scanIntervalKey) private var scanInterval = WiFiSettings.defaultScanInterval

    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $selection) { item in
                Label(item.title, systemImage: item.symbol).tag(item)
            }
            .listStyle(.sidebar)
            .safeAreaInset(edge: .bottom) {
                Picker("Appearance", selection: $appearance) {
                    ForEach(Appearance.allCases, id: \.self) { mode in
                        Image(systemName: mode.symbol).accessibilityLabel(mode.label).help(mode.label).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .padding(12)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.sidebarBackground)
            .navigationSplitViewColumnWidth(min: 190, ideal: 210)
        } detail: {
            switch selection {
            case .wifi: WiFiAnalyzerView(scanner: scanner, locationManager: locationManager)
            case .lan: LANScanView(model: lanScan)
            case .internet: InternetCheckView(model: internetCheck)
            case .speed: SpeedTestView(model: speedTest)
            }
        }
        .tint(Theme.accent)
        // Only prompt on first launch; requestPermission() opens System Settings when denied.
        .task {
            if locationManager.authorizationStatus == .notDetermined { locationManager.requestPermission() }
        }
        .task(id: scanner.isPaused) {
            guard !scanner.isPaused else { return }
            while !Task.isCancelled {
                await scanner.scan()
                try? await Task.sleep(for: .seconds(scanInterval))
            }
        }
        // SSIDs only appear once access is granted, so rescan right away.
        .onChange(of: locationManager.authorizationStatus) {
            Task { await scanner.scan() }
        }
    }
}
