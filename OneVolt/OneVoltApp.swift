import SwiftUI

@main
struct OneVoltApp: App {
    // Centralized state, shared across every screen (PRD §7).
    @StateObject private var store = DeviceStore()

    var body: some Scene {
        WindowGroup {
            AppLayout()
                .environmentObject(store)
                .tint(store.preferences.ringColor.color)
                .preferredColorScheme(store.appTheme.colorScheme)
        }
    }
}
