import SwiftUI

/// Vertically scrolling primary device list with sorting (PRD §6 "BatteryList").
struct BatteryListView: View {
    @EnvironmentObject private var store: DeviceStore
    @State private var editingDevice: Device?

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
            .sheet(item: $editingDevice) { device in
                EditDeviceSheet(
                    draftName: device.name,
                    selectedKind: device.kind,
                    hasCustomization: store.hasCustomization(for: device.id),
                    onSave: { name, kind in
                        store.updateDevice(id: device.id, name: name, kind: kind)
                    },
                    onReset: { store.clearCustomization(for: device.id) }
                )
                .presentationDetents([.medium, .large])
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
                        Button("Edit", systemImage: "pencil") {
                            editingDevice = device
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Edit sheet (name + icon)

private struct EditDeviceSheet: View {
    @State var draftName: String
    @State var selectedKind: DeviceKind
    let hasCustomization: Bool
    let onSave: (String, DeviceKind) -> Void
    let onReset: () -> Void

    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Device name", text: $draftName)
                        .textInputAutocapitalization(.words)
                        .focused($focused)
                        .submitLabel(.done)
                }

                Section("Icon") {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(DeviceKind.allCases) { kind in
                            IconChoiceButton(
                                kind: kind,
                                isSelected: selectedKind == kind
                            ) {
                                selectedKind = kind
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                }

                if hasCustomization {
                    Section {
                        Button("Reset to Original", role: .destructive) {
                            onReset()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Edit Device")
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
        onSave(draftName, selectedKind)
        dismiss()
    }
}

private struct IconChoiceButton: View {
    let kind: DeviceKind
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.primary.opacity(isSelected ? 0.12 : 0.06))
                        .frame(height: 56)
                    Image(systemName: kind.symbolName)
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 2)
                )

                Text(kind.displayName)
                    .font(.caption2)
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)
            }
        }
        .accessibilityLabel(kind.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
        case .scanning:     return "Scanning for BLE batteries and nearby Apple accessories…"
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
            Text("Pair a BLE accessory in Settings → Bluetooth, or open your AirPods case nearby, then pull to refresh.\nAirPods levels are approximate (≈10%) and only update while the case is advertising.")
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
