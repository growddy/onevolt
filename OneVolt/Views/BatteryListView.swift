import SwiftUI

/// Vertically scrolling primary device list with sorting (PRD §6 "BatteryList").
struct BatteryListView: View {
    @EnvironmentObject private var store: DeviceStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    BluetoothBanner(state: store.bluetoothState)

                    if store.devices.isEmpty {
                        EmptyStateView()
                    } else {
                        section(title: "Connected", devices: store.connectedDevices)
                        section(title: "Disconnected", devices: store.disconnectedDevices)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Battery")
            .refreshable { store.startScanning() }
        }
    }

    @ViewBuilder
    private func section(title: String, devices: [Device]) -> some View {
        if !devices.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 4)

                ForEach(devices) { device in
                    if device.isPaired {
                        GroupedDeviceCard(device: device)
                    } else {
                        DeviceCard(device: device)
                    }
                }
            }
        }
    }
}

// MARK: - Supporting views

private struct BluetoothBanner: View {
    let state: BluetoothManager.State

    private var message: String? {
        switch state {
        case .poweredOff:   return "Bluetooth is off. Turn it on to read live battery levels."
        case .unauthorized: return "Bluetooth permission denied. Enable it in Settings to read live batteries."
        case .unsupported:  return "This device does not support Bluetooth LE."
        default:            return nil
        }
    }

    var body: some View {
        if let message {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color(red: 1.00, green: 0.58, blue: 0.00))
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
        }
    }
}

private struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "dot.radiowaves.left.and.right")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("No devices found")
                .font(.headline)
            Text("Pull to scan for nearby Bluetooth devices, or enable sample devices in the More tab.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
    }
}

#Preview {
    BatteryListView()
        .environmentObject(DeviceStore())
}
