import SwiftUI

/// Style + guidance for home-screen widgets.
/// Device selection is per widget instance (Edit Widget on the Home Screen).
struct WidgetConfigView: View {
    @EnvironmentObject private var store: DeviceStore

    var body: some View {
        List {
            Section {
                Text("Each home screen widget picks its own devices. Long-press a widget → Edit Widget to choose up to 4 devices for that instance.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section {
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
            } header: {
                Text("Layout Preview")
            } footer: {
                Text("Shows how 1–4 devices arrange in the 2×2 widget layout.")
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

    private var previewEntries: [(device: Device, reading: BatteryReading)] {
        Array(store.selectableRows.prefix(4).map { ($0.device, $0.reading) })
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
