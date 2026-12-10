import SwiftUI

@main
struct AirwavesApp: App {
    @AppStorage("appearance") private var appearance = Appearance.system

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onAppear { appearance.apply() }
                .onChange(of: appearance) { appearance.apply() }
        }
        Settings {
            SettingsView()
        }
    }
}
