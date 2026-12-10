import SwiftUI

@main
struct AirwavesApp: App {
    @AppStorage("appearance") private var appearance = Appearance.system
    @AppStorage(WiFiSettings.scanIntervalKey) private var scanInterval = WiFiSettings.defaultScanInterval
    // Owned here so scanning continues in the menu bar after the window closes.
    @State private var scanner = WiFiScannerService()
    @State private var locationManager = LocationPermissionManager()

    var body: some Scene {
        Window("Airwaves", id: "main") {
            RootView(scanner: scanner, locationManager: locationManager)
                .onAppear { appearance.apply() }
                .onChange(of: appearance) { appearance.apply() }
        }
        .defaultSize(width: 1280, height: 860)
        .windowToolbarStyle(.unifiedCompact)
        MenuBarExtra {
            MenuBarPanel(health: health)
        } label: {
            Image(systemName: health.menuBarSymbol)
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
        .menuBarExtraStyle(.window)
        Settings {
            SettingsView()
        }
    }

    private var health: WiFiHealth { WiFiHealth(tracked: scanner.trackedNetworks) }
}
