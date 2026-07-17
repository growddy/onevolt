import SwiftUI

/// Shared visual helpers for battery + status presentation.
enum StatusStyle {
    /// Color used for a battery level fill / text on the main list.
    static func batteryColor(for reading: BatteryReading) -> Color {
        guard reading.status.isOnline, let level = reading.level else {
            return .secondary
        }
        if reading.isCharging { return Color(red: 0.20, green: 0.78, blue: 0.35) }
        switch level {
        case ..<20:  return Color(red: 1.00, green: 0.23, blue: 0.19) // red
        case ..<40:  return Color(red: 1.00, green: 0.58, blue: 0.00) // orange
        default:     return .primary
        }
    }

    static func statusText(for reading: BatteryReading) -> String {
        switch reading.status {
        case .connected:    return "Connected"
        case .charging:     return "Charging"
        case .disconnected: return "Disconnected"
        case .unknown:      return "Unknown"
        }
    }

    static func levelText(for reading: BatteryReading) -> String {
        if let level = reading.level { return "\(level)%" }
        return "—"
    }
}
