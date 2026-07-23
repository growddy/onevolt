import SwiftUI

/// Dynamic 2×2 widget layout (PRD §6 "WidgetGrid").
///  • 1 device  → centered
///  • 2 devices → side by side
///  • 3 devices → two on top, one centered below
///  • 4 devices → 2×2 grid
struct WidgetGrid: View {
    let entries: [(device: Device, reading: BatteryReading)]
    let ringColor: Color

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let ring = side * 0.34

            Group {
                switch entries.count {
                case 0:
                    EmptyWidget()
                case 1:
                    cell(entries[0], ring: ring)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                case 2:
                    HStack(spacing: side * 0.12) {
                        cell(entries[0], ring: ring)
                        cell(entries[1], ring: ring)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                case 3:
                    VStack(spacing: side * 0.08) {
                        HStack(spacing: side * 0.12) {
                            cell(entries[0], ring: ring * 0.88)
                            cell(entries[1], ring: ring * 0.88)
                        }
                        cell(entries[2], ring: ring * 0.88)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                default:
                    VStack(spacing: side * 0.06) {
                        HStack(spacing: side * 0.08) {
                            cell(entries[0], ring: ring * 0.88)
                            cell(entries[1], ring: ring * 0.88)
                        }
                        HStack(spacing: side * 0.08) {
                            cell(entries[2], ring: ring * 0.88)
                            cell(entries[3], ring: ring * 0.88)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private func cell(_ entry: (device: Device, reading: BatteryReading), ring: CGFloat) -> some View {
        VStack(spacing: 6) {
            BatteryRing(kind: entry.device.kind,
                        reading: entry.reading,
                        ringColor: ringColor,
                        diameter: ring,
                        lineWidth: max(4, ring * 0.09))
            Text(entry.reading.level.map { "\($0)%" } ?? "—")
                .font(.system(size: ring * 0.24, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(entry.reading.status.isOnline ? .primary : .secondary)
        }
    }
}

private struct EmptyWidget: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "square.grid.2x2")
                .font(.title)
                .foregroundStyle(.secondary)
            Text("No devices selected")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// A framed 2×2 widget "chrome" wrapper for previews.
/// The chosen appearance affects only the widget background + text colors.
struct WidgetPreviewCard: View {
    let entries: [(device: Device, reading: BatteryReading)]
    let preferences: WidgetPreferences
    @Environment(\.colorScheme) private var systemScheme

    private var effectiveScheme: ColorScheme {
        preferences.appearance.colorScheme ?? systemScheme
    }

    var body: some View {
        WidgetGrid(entries: entries, ringColor: preferences.ringColor.color)
            .padding(16)
            .frame(width: 170, height: 170)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(effectiveScheme == .dark
                          ? Color.black
                          : Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .environment(\.colorScheme, effectiveScheme)
    }
}
