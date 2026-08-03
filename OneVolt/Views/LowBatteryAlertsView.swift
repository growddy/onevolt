import SwiftUI

/// Configure per-device low-battery notification thresholds (5%…30%).
struct LowBatteryAlertsView: View {
    @EnvironmentObject private var store: DeviceStore

    var body: some View {
        List {
            Section {
                Toggle("Enable Alerts", isOn: Binding(
                    get: { store.lowBatteryPreferences.isEnabled },
                    set: { enabled in
                        store.lowBatteryPreferences.isEnabled = enabled
                        if enabled {
                            LowBatteryNotifier.shared.requestAuthorizationIfNeeded()
                        }
                    }
                ))
            } footer: {
                Text("Notify when a device drops to its set level. Alerts fire once per dip, then again only after battery recovers above the threshold.")
            }

            if store.lowBatteryPreferences.isEnabled {
                if store.devices.isEmpty {
                    Section {
                        Text("No devices yet. Connect a Bluetooth device to set an alert level.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section {
                        ForEach(store.devices) { device in
                            DeviceAlertRow(device: device)
                        }
                    } header: {
                        Text("Devices")
                    } footer: {
                        Text("Choose 5%–30% in 5% steps for each device.")
                    }
                }
            }
        }
        .navigationTitle("Low Battery Alerts")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Per-device row

private struct DeviceAlertRow: View {
    @EnvironmentObject private var store: DeviceStore
    let device: Device

    private var isEnabled: Binding<Bool> {
        Binding(
            get: { store.lowBatteryPreferences.isDeviceEnabled(device.id) },
            set: { store.setLowBatteryAlert(enabled: $0, for: device.id) }
        )
    }

    private var threshold: Binding<LowBatteryThreshold> {
        Binding(
            get: { store.lowBatteryPreferences.threshold(for: device.id) },
            set: { store.setLowBatteryThreshold($0, for: device.id) }
        )
    }

    private var deviceEnabled: Bool {
        store.lowBatteryPreferences.isDeviceEnabled(device.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: isEnabled) {
                HStack(spacing: 12) {
                    Image(systemName: device.kind.symbolName)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .frame(width: 28, alignment: .center)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(device.name)
                        if let level = device.visibleReadings.compactMap(\.level).min() {
                            Text("Now \(level)%")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            if deviceEnabled {
                Picker("Alert at", selection: threshold) {
                    ForEach(LowBatteryThreshold.allCases) { value in
                        Text(value.displayName).tag(value)
                    }
                }
                .accessibilityLabel("Alert threshold for \(device.name)")
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    NavigationStack {
        LowBatteryAlertsView()
    }
    .environmentObject(DeviceStore())
}
