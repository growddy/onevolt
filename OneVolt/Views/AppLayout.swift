import SwiftUI

/// Main wrapper: bottom navigation bar + view router (PRD §6 "AppLayout").
struct AppLayout: View {
    @EnvironmentObject private var store: DeviceStore
    @State private var selection: Tab = .battery

    enum Tab: Hashable { case battery, more }

    var body: some View {
        TabView(selection: $selection) {
            BatteryListView()
                .tabItem {
                    Label("Battery", systemImage: "battery.100")
                }
                .tag(Tab.battery)

            MoreView()
                .tabItem {
                    Label("More", systemImage: "ellipsis.circle")
                }
                .tag(Tab.more)
        }
        .onAppear { store.startScanning() }
    }
}

#Preview {
    AppLayout()
        .environmentObject(DeviceStore())
}
