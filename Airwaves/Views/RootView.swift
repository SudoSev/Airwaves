import AppKit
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

    var color: Color {
        switch self {
        case .wifi: .blue
        case .lan: .green
        case .internet: .orange
        case .speed: .purple
        }
    }
}

struct RootView: View {
    @AppStorage("sidebarSelection") private var selection = SidebarItem.wifi
    @AppStorage("appearance") private var appearance = Appearance.system
    let scanner: WiFiScannerService
    let locationManager: LocationPermissionManager
    // Owned here so work continues while another tool is shown.
    @State private var lanScan = LANScanModel()
    @State private var internetCheck = InternetCheckModel()
    @State private var speedTest = SpeedTestModel()
    @State private var welcomeDismissed = false

    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $selection) { item in
                Label {
                    Text(item.title).font(.system(size: 14))
                } icon: {
                    Image(systemName: item.symbol)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(item.color, in: RoundedRectangle(cornerRadius: 7))
                }
                .padding(.vertical, 5)
                .tag(item)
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
            .navigationSplitViewColumnWidth(min: 190, ideal: 210)
        } detail: {
            Group {
                switch selection {
                case .wifi: WiFiAnalyzerView(scanner: scanner, locationManager: locationManager)
                case .lan: LANScanView(model: lanScan)
                case .internet: InternetCheckView(model: internetCheck)
                case .speed: SpeedTestView(model: speedTest)
                }
            }
            .navigationSplitViewColumnWidth(min: 900, ideal: 1070)
            .frame(minHeight: 640)
        }
        .hidingToolbarTitle()
        .tint(Theme.accent)
        .sheet(isPresented: .constant(locationManager.isStatusKnown && locationManager.authorizationStatus == .notDetermined && !welcomeDismissed)) {
            WelcomeSheet {
                welcomeDismissed = true
                locationManager.requestPermission()
            }
        }
    }
}

private struct WelcomeSheet: View {
    let requestLocation: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 64, height: 64)
            Text("Welcome to Airwaves").font(.title2.bold())
            Text("macOS only shows Wi-Fi network names to apps with Location access. Airwaves uses it for that alone and never stores or shares your location.")
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button("Continue", action: requestLocation)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .padding(.top, 6)
        }
        .padding(32)
        .frame(width: 380)
        .interactiveDismissDisabled()
    }
}

private extension View {
    /// `toolbar(removing:)` needs macOS 15; on 14 the window title stays visible.
    @ViewBuilder func hidingToolbarTitle() -> some View {
        if #available(macOS 15, *) { toolbar(removing: .title) } else { self }
    }
}
