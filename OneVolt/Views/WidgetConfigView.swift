import SwiftUI

/// Widget customization: device selection (max 3), ring color, appearance,
/// plus a live 2×2 preview (PRD §5, §6 "WidgetConfig").
struct WidgetConfigView: View {
    @EnvironmentObject private var store: DeviceStore

    var body: some View {
        List {
            Section {
                HStack {
                    Spacer()
                    WidgetPreviewCard(entries: store.widgetSelection,
                                      preferences: store.preferences)
                    Spacer()
                }
                .padding(.vertical, 8)
                .listRowBackground(Color.clear)
            } header: {
                Text("Preview")
            }

            Section {
                ForEach(selectableRows, id: \.key) { row in
                    Button {
                        store.toggleSelection(row.key)
                    } label: {
                        SelectionRow(
                            device: row.device,
                            reading: row.reading,
                            isSelected: store.isSelected(row.key),
                            isDisabled: !store.isSelected(row.key) && store.selectionIsFull
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!store.isSelected(row.key) && store.selectionIsFull)
                }
            } header: {
                Text("Devices")
            } footer: {
                Text("Select up to \(WidgetPreferences.maxSelection) devices. \(store.preferences.selectedKeys.count)/\(WidgetPreferences.maxSelection) selected.")
            }

            Section("Battery Ring Color") {
                RingColorPicker(selection: $store.preferences.ringColor)
                    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
            }

            Section("Widget Appearance") {
                Picker("Appearance", selection: $store.preferences.appearance) {
                    ForEach(WidgetAppearance.allCases) { appearance in
                        Text(appearance.displayName).tag(appearance)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
        .navigationTitle("Widget")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var selectableRows: [(key: String, device: Device, reading: BatteryReading)] {
        store.devices.flatMap { device in
            device.selectableReadings.map { reading in
                (key: device.selectionKey(for: reading), device: device, reading: reading)
            }
        }
    }
}

// MARK: - Rows & pickers

private struct SelectionRow: View {
    let device: Device
    let reading: BatteryReading
    let isSelected: Bool
    let isDisabled: Bool

    private var title: String {
        if let side = reading.side { return "\(device.name) \(side.label)" }
        return device.name
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)

            Image(systemName: device.kind.symbolName)
                .frame(width: 24)
                .foregroundStyle(.secondary)

            Text(title)
                .foregroundStyle(isDisabled ? .secondary : .primary)

            Spacer()

            Text(StatusStyle.levelText(for: reading))
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
        .opacity(isDisabled ? 0.5 : 1)
    }
}

private struct RingColorPicker: View {
    @Binding var selection: RingColor

    var body: some View {
        HStack(spacing: 16) {
            ForEach(RingColor.allCases) { color in
                Button {
                    selection = color
                } label: {
                    Circle()
                        .fill(color.color)
                        .frame(width: 32, height: 32)
                        .overlay(
                            Circle()
                                .stroke(Color.primary, lineWidth: selection == color ? 3 : 0)
                                .padding(-3)
                        )
                        .accessibilityLabel(color.displayName)
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }
}
