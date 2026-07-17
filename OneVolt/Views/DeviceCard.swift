import SwiftUI

/// Base card for standard single-battery devices (PRD §6 "DeviceCard").
struct DeviceCard: View {
    let device: Device

    private var reading: BatteryReading { device.readings.first ?? device.readings[0] }

    var body: some View {
        HStack(spacing: 16) {
            DeviceIconView(kind: device.kind, dimmed: !device.isOnline)

            VStack(alignment: .leading, spacing: 4) {
                Text(device.name)
                    .font(.headline)
                    .foregroundStyle(device.isOnline ? .primary : .secondary)

                HStack(spacing: 6) {
                    StatusDot(reading: reading)
                    Text(StatusStyle.statusText(for: reading))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if !reading.status.isOnline, let date = reading.lastConnected {
                    Text(date.lastConnectedString())
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer(minLength: 8)

            BatteryLevelLabel(reading: reading)
        }
        .padding(16)
        .background(CardBackground())
    }
}

// MARK: - Reusable card sub-components

struct BatteryLevelLabel: View {
    let reading: BatteryReading

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 4) {
                if reading.isCharging {
                    Image(systemName: "bolt.fill")
                        .font(.footnote)
                        .foregroundStyle(Color(red: 0.20, green: 0.78, blue: 0.35))
                }
                Text(StatusStyle.levelText(for: reading))
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(StatusStyle.batteryColor(for: reading))
            }
            if reading.level != nil {
                Text("Battery")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

struct StatusDot: View {
    let reading: BatteryReading

    private var color: Color {
        switch reading.status {
        case .connected:    return Color(red: 0.20, green: 0.78, blue: 0.35)
        case .charging:     return Color(red: 0.20, green: 0.78, blue: 0.35)
        case .disconnected: return Color.secondary
        case .unknown:      return Color(red: 1.00, green: 0.58, blue: 0.00)
        }
    }

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 7, height: 7)
    }
}

struct DeviceIconView: View {
    let kind: DeviceKind
    var dimmed: Bool = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.06))
                .frame(width: 44, height: 44)
            Image(systemName: kind.symbolName)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(dimmed ? Color.secondary : Color.primary)
        }
        .opacity(dimmed ? 0.7 : 1)
    }
}

struct CardBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Color(.secondarySystemGroupedBackground))
    }
}
