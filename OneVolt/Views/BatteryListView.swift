import SwiftUI

/// Vertically scrolling primary device list with sorting (PRD §6 "BatteryList").
struct BatteryListView: View {
    @EnvironmentObject private var store: DeviceStore
    @State private var renamingDevice: Device?
    @State private var draftName = ""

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
            .sheet(item: $renamingDevice) { device in
                RenameDeviceSheet(
                    deviceName: device.name,
                    draftName: $draftName,
                    hasCustomName: store.customName(for: device.id) != nil,
                    onSave: { store.renameDevice(id: device.id, to: $0) },
                    onReset: { store.clearCustomName(for: device.id) }
                )
                .presentationDetents([.height(220)])
            }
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
                    Group {
                        if device.isPaired {
                            GroupedDeviceCard(device: device)
                        } else {
                            DeviceCard(device: device)
                        }
                    }
                    .contextMenu {
                        Button("Rename", systemImage: "pencil") {
                            draftName = device.name
                            renamingDevice = device
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Rename sheet

private struct RenameDeviceSheet: View {
    let deviceName: String
    @Binding var draftName: String
    let hasCustomName: Bool
    let onSave: (String) -> Void
    let onReset: () -> Void

    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                TextField("Device name", text: $draftName)
                    .textInputAutocapitalization(.words)
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit(save)

                if hasCustomName {
                    Button("Reset to Original Name", role: .destructive) {
                        onReset()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Rename")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear { focused = true }
        }
    }

    private func save() {
        onSave(draftName)
        dismiss()
    }
}

// MARK: - Supporting views

private struct BluetoothBanner: View {
    let state: BluetoothManager.State

    private var message: String? {
        switch state {
        case .poweredOff:   return "Bluetooth is off. Turn it on to read live battery levels."
        case .unauthorized: return "Bluetooth permission denied. Enable it in Settings → OneVolt."
        case .unsupported:  return "This device does not support Bluetooth LE."
        case .scanning:     return "Scanning for BLE devices with battery service…"
        default:            return nil
        }
    }

    private var isWarning: Bool {
        switch state {
        case .poweredOff, .unauthorized, .unsupported: return true
        default: return false
        }
    }

    var body: some View {
        if let message {
            HStack(spacing: 10) {
                if state == .scanning {
                    ProgressView()
                } else if isWarning {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color(red: 1.00, green: 0.58, blue: 0.00))
                } else {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                        .foregroundStyle(.secondary)
                }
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
            Text("Pair a BLE accessory in Settings → Bluetooth, keep it awake, then pull to refresh.\nAirPods and many Apple accessories can’t be read by third-party apps.")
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
