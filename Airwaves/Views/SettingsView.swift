import AppKit
import SwiftUI

enum Appearance: String, CaseIterable {
    case system, light, dark

    var label: String { rawValue.capitalized }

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

    var body: some View {
        Form {
            Picker("Appearance", selection: $appearance) {
                ForEach(Appearance.allCases, id: \.self) { Text($0.label) }
            }
            .pickerStyle(.radioGroup)
        }
        .padding(20)
        .frame(width: 360)
    }
}
