import SwiftUI

// MARK: - Ring color (independent of app theme, PRD §5 "Theming")

enum RingColor: String, Codable, CaseIterable, Identifiable {
    case green
    case blue
    case purple
    case orange
    case red

    var id: String { rawValue }

    var displayName: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .green:  return Color(red: 0.20, green: 0.78, blue: 0.35) // systemGreen
        case .blue:   return Color(red: 0.00, green: 0.48, blue: 1.00) // systemBlue
        case .purple: return Color(red: 0.35, green: 0.34, blue: 0.84) // systemIndigo
        case .orange: return Color(red: 1.00, green: 0.58, blue: 0.00) // systemOrange
        case .red:    return Color(red: 1.00, green: 0.23, blue: 0.19) // systemRed
        }
    }
}

// MARK: - Widget appearance (affects widget bg + text only, PRD §5)

enum WidgetAppearance: String, Codable, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .dark:   return .dark
        }
    }
}

// MARK: - Persisted widget + app preferences

struct WidgetPreferences: Codable, Equatable {
    /// Stable keys of the readings chosen for the widget (max 3).
    /// A key is "deviceID" or "deviceID|L" / "deviceID|R" for paired sides.
    var selectedKeys: [String] = []
    var ringColor: RingColor = .green
    var appearance: WidgetAppearance = .system

    static let maxSelection = 3
}

// MARK: - Stable selection keys

extension Device {
    /// Selectable widget rows for this device (one per meaningful reading).
    var selectableReadings: [BatteryReading] { visibleReadings }

    func selectionKey(for reading: BatteryReading) -> String {
        if let side = reading.side { return "\(id)|\(side.rawValue)" }
        return id
    }
}
