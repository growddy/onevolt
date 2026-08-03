import SwiftUI

struct MoreView: View {
    @EnvironmentObject private var store: DeviceStore

    var body: some View {
        NavigationStack {
            List {
                // Primary destination: widget configuration.
                Section("Home Screen Widget") {
                    NavigationLink {
                        WidgetConfigView()
                    } label: {
                        MoreRow(icon: "square.grid.2x2.fill",
                                tint: store.preferences.ringColor.color,
                                title: "Widget Style",
                                subtitle: "Ring color and appearance for home screen widgets")
                    }
                }

                Section("Devices") {
                    Toggle(isOn: $store.showSampleDevices) {
                        MoreRow(icon: "sparkles",
                                tint: Color(red: 0.20, green: 0.78, blue: 0.35),
                                title: "Show Sample Devices",
                                subtitle: "Display example devices alongside real ones")
                    }
                }

                Section {
                    Picker(selection: $store.appTheme) {
                        ForEach(AppTheme.allCases) { theme in
                            Text(theme.displayName).tag(theme)
                        }
                    } label: {
                        MoreRow(icon: "paintbrush.fill",
                                tint: Color(red: 0.00, green: 0.48, blue: 1.00),
                                title: "App Theme")
                    }
                } header: {
                    Text("Appearance")
                } footer: {
                    Text("System follows your device appearance settings.")
                }

                Section("Notifications") {
                    NavigationLink {
                        LowBatteryAlertsView()
                    } label: {
                        MoreRow(icon: "bell.badge.fill",
                                tint: Color(red: 1.00, green: 0.23, blue: 0.19),
                                title: "Low Battery Alerts",
                                subtitle: lowBatterySubtitle)
                    }
                }

                // Declarative placeholder sections — extend freely later.
                ForEach(MoreSection.placeholders) { section in
                    Section(section.title) {
                        ForEach(section.items) { item in
                            MoreRow(icon: item.icon,
                                    tint: item.tint,
                                    title: item.title,
                                    subtitle: item.subtitle)
                            .foregroundStyle(.primary)
                        }
                    }
                }

                Section {
                    HStack {
                        Text("OneVolt")
                        Spacer()
                        Text("Version 1.0")
                            .foregroundStyle(.secondary)
                    }
                    .font(.footnote)
                }
            }
            .navigationTitle("More")
        }
    }

    private var lowBatterySubtitle: String {
        if store.lowBatteryPreferences.isEnabled {
            let count = store.lowBatteryPreferences.enabledDeviceIDs.count
            return count == 0
                ? "On — no devices selected"
                : "On — \(count) device\(count == 1 ? "" : "s")"
        }
        return "Off"
    }
}

#Preview {
    MoreView()
        .environmentObject(DeviceStore())
}

// MARK: - Declarative row model (extensible)

struct MoreItem: Identifiable {
    let id = UUID()
    let icon: String
    let tint: Color
    let title: String
    let subtitle: String?
}

struct MoreSection: Identifiable {
    let id = UUID()
    let title: String
    let items: [MoreItem]

    /// Future features live here as placeholders for now.
    static let placeholders: [MoreSection] = [
        MoreSection(title: "Support", items: [
            MoreItem(icon: "questionmark.circle.fill",
                     tint: Color(red: 1.00, green: 0.58, blue: 0.00),
                     title: "Help & Feedback",
                     subtitle: "Coming soon")
        ])
    ]
}

// MARK: - Row view

private struct MoreRow: View {
    let icon: String
    let tint: Color
    let title: String
    var subtitle: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(tint)
                    .frame(width: 30, height: 30)
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
