import SwiftUI

/// Style + guidance for home-screen widgets.
/// Device selection is per widget instance (Edit Widget on the Home Screen).
struct WidgetConfigView: View {
    @EnvironmentObject private var store: DeviceStore
    /// Visual-only: which 1–4 device layout to preview. Does not change widgets.
    @State private var previewCount = 4

    var body: some View {
        List {
            Section {
                Text("Each home screen widget picks its own devices. Long-press a widget → Edit Widget to choose up to 4 devices for that instance.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section {
                Picker("Devices", selection: $previewCount) {
                    ForEach(1...4, id: \.self) { count in
                        Text("\(count)").tag(count)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Layout preview device count")

                HStack {
                    Spacer()
                    WidgetPreviewCard(
                        entries: previewEntries,
                        preferences: store.preferences
                    )
                    Spacer()
                }
                .padding(.vertical, 8)
                .listRowBackground(Color.clear)
                .animation(.snappy(duration: 0.25), value: previewCount)
            } header: {
                Text("Layout Preview")
            } footer: {
                Text(layoutPreviewFooter)
            }

            Section("Ring Color") {
                RingColorPicker(selection: Binding(
                    get: { store.preferences.ringColor },
                    set: { store.preferences.ringColor = $0 }
                ))
                .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
            }

            Section {
                Picker("Appearance", selection: Binding(
                    get: { store.preferences.appearance },
                    set: { store.preferences.appearance = $0 }
                )) {
                    ForEach(WidgetAppearance.allCases) { appearance in
                        Text(appearance.displayName).tag(appearance)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Appearance")
            } footer: {
                Text("These apply to all OneVolt home screen widgets.")
            }
        }
        .navigationTitle("Widget Style")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var layoutPreviewFooter: String {
        switch previewCount {
        case 1: return "1 device — centered."
        case 2: return "2 devices — side by side."
        case 3: return "3 devices — two on top, one centered below."
        default: return "4 devices — 2×2 grid."
        }
    }

    /// Pads with sample readings so every layout count always renders fully.
    private var previewEntries: [(device: Device, reading: BatteryReading)] {
        var rows = store.selectableRows.map { ($0.device, $0.reading) }
        if rows.count < previewCount {
            let fillers = SampleData.devices.flatMap { device in
                device.selectableReadings.map { (device, $0) }
            }
            for filler in fillers where rows.count < previewCount {
                let key = filler.0.selectionKey(for: filler.1)
                if !rows.contains(where: { $0.0.selectionKey(for: $0.1) == key }) {
                    rows.append(filler)
                }
            }
        }
        return Array(rows.prefix(previewCount))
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
