import SwiftUI

/// Defaults + guidance for home-screen widgets.
/// Device selection is per widget instance (Edit Widget on the Home Screen).
struct WidgetConfigView: View {
    @EnvironmentObject private var store: DeviceStore

    var body: some View {
        List {
            Section {
                Text("Each home screen widget picks its own devices. Long-press a widget → Edit Widget to choose up to 3 devices for that instance.")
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
                Text("Shows how 1–3 devices arrange in the 2×2 widget layout.")
            }

            Section("Default Ring Color") {
                RingColorPicker(selection: $store.preferences.ringColor)
                    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
            }

            Section {
                Picker("Appearance", selection: $store.preferences.appearance) {
                    ForEach(WidgetAppearance.allCases) { appearance in
                        Text(appearance.displayName).tag(appearance)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Default Appearance")
            } footer: {
                Text("New widgets start with these defaults. You can still change color and appearance per widget when editing it.")
            }
        }
        .navigationTitle("Widget")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var previewEntries: [(device: Device, reading: BatteryReading)] {
        Array(store.selectableRows.prefix(3).map { ($0.device, $0.reading) })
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
