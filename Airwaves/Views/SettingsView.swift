import AppKit
import SwiftUI

enum Appearance: String, CaseIterable {
    case system, light, dark

    var label: String { rawValue.capitalized }

    var symbol: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }

    // Setting NSApp.appearance is more reliable than preferredColorScheme(nil) and also themes the Settings window.
    @MainActor func apply() {
        switch self {
        case .system: NSApp.appearance = nil
        case .light:  NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:   NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

struct SettingsView: View {
    @AppStorage("appearance") private var appearance = Appearance.system
    @AppStorage(WiFiSettings.scanIntervalKey) private var scanInterval = WiFiSettings.defaultScanInterval
    @AppStorage(WiFiSettings.removeInactiveKey) private var removeInactive = WiFiSettings.defaultRemoveInactiveMinutes
    @AppStorage(WiFiSettings.historyKey) private var historyHours = WiFiSettings.defaultHistoryHours

    var body: some View {
        Form {
            Picker("Appearance", selection: $appearance) {
                ForEach(Appearance.allCases, id: \.self) { Text($0.label) }
            }
            .pickerStyle(.radioGroup)

            Section("Wi-Fi") {
                Picker("Scan every", selection: $scanInterval) {
                    ForEach(WiFiSettings.scanIntervals, id: \.self) { Text("\($0) s").tag($0) }
                }
                Picker("Remove inactive networks after", selection: $removeInactive) {
                    ForEach(WiFiSettings.removeInactiveOptions, id: \.self) { Text($0 == 0 ? "Never" : "\($0) min").tag($0) }
                }
                Picker("Keep signal history for", selection: $historyHours) {
                    ForEach(WiFiSettings.historyOptions, id: \.self) { Text($0 == 0 ? "Forever" : "\($0) h").tag($0) }
                }
            }
        }
        .padding(20)
        .frame(width: 420)
    }
}
