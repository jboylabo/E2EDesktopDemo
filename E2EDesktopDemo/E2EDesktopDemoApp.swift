import SwiftUI

@main
struct E2EDesktopDemoApp: App {
    @State private var store = InspectorStore()

    var body: some Scene {
        WindowGroup("Webhook & Event Inspector") {
            ContentView(store: store)
        }
        .defaultSize(width: 1040, height: 680)

        Window("Inspector Settings", id: "settings") {
            SettingsView(store: store)
        }
        .windowResizability(.contentSize)

        Settings {
            SettingsView(store: store)
        }
    }
}
