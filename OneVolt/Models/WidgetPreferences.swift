import SwiftUI

// MARK: - Ring color

enum RingColor: String, Codable, CaseIterable, Identifiable {
    case red
    case orange
    case yellow
    case green
    case blue
    case indigo
    case violet
    case purple

    static let allCases: [RingColor] = [
        .red, .orange, .yellow, .green, .blue, .indigo, .violet
    ]

    var id: String { rawValue }

    var displayName: String {
        self == .purple ? "Violet" : rawValue.capitalized
    }

    var color: Color {
        switch self {
        case .red:    return Color(red: 1.00, green: 0.23, blue: 0.19)
        case .orange: return Color(red: 1.00, green: 0.58, blue: 0.00)
        case .yellow: return Color(red: 1.00, green: 0.80, blue: 0.00)
        case .green:  return Color(red: 0.20, green: 0.78, blue: 0.35)
        case .blue:   return Color(red: 0.00, green: 0.48, blue: 1.00)
        case .indigo: return Color(red: 0.29, green: 0.00, blue: 0.51)
        case .violet: return Color(red: 0.56, green: 0.00, blue: 1.00)
        case .purple: return Color(red: 0.56, green: 0.00, blue: 1.00)
        }
    }
}

// MARK: - Appearance (app + widget)

enum AppTheme: String, Codable, CaseIterable, Identifiable {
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

typealias WidgetAppearance = AppTheme

// MARK: - App-level widget defaults

struct WidgetPreferences: Codable, Equatable {
    var ringColor: RingColor = .green
    var appearance: WidgetAppearance = .system

    static let maxSelection = 4
}

// MARK: - Stable selection keys

extension Device {
    var selectableReadings: [BatteryReading] { visibleReadings }

    func selectionKey(for reading: BatteryReading) -> String {
        if let side = reading.side { return "\(id)|\(side.rawValue)" }
        return id
    }
}
