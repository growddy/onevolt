import SwiftUI

/// Extended card for paired (L/R) devices (PRD §6 "GroupedDeviceCard").
/// The device name shows once; L and R render on their own rows and always
/// stay grouped inside the same card.
struct GroupedDeviceCard: View {
    let device: Device

    private var rows: [BatteryReading] {
        // Show only sides that report data, but keep the grouped container.
        device.visibleReadings.sorted {
            ($0.side?.sortOrder ?? 99) < ($1.side?.sortOrder ?? 99)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 16) {
                DeviceIconView(kind: device.kind, dimmed: !device.isOnline)
                Text(device.name)
                    .font(.headline)
                    .foregroundStyle(device.isOnline ? .primary : .secondary)
                Spacer(minLength: 0)
            }

            VStack(spacing: 10) {
                ForEach(rows) { reading in
                    SideRow(reading: reading)
                    if reading.id != rows.last?.id {
                        Divider().opacity(0.4)
                    }
                }
            }
            .padding(.leading, 60) // align rows under the name, past the icon
        }
        .padding(16)
        .background(CardBackground())
    }
}

private struct SideRow: View {
    let reading: BatteryReading

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                StatusDot(reading: reading)

                Text(StatusStyle.statusText(for: reading))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if let side = reading.side {
                    Text(side == .chargingCase ? side.longName : side.label)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                if reading.isCharging {
                    Image(systemName: "bolt.fill")
                        .font(.footnote)
                        .foregroundStyle(Color(red: 0.20, green: 0.78, blue: 0.35))
                }
                Text(StatusStyle.levelText(for: reading))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(StatusStyle.batteryColor(for: reading))
            }

            if !reading.status.isOnline, let date = reading.lastConnected {
                Text(date.lastConnectedString())
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}
