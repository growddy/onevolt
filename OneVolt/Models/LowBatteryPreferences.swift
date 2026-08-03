import Foundation

/// Percent thresholds available for low-battery notifications.
enum LowBatteryThreshold: Int, Codable, CaseIterable, Identifiable {
    case five = 5
    case ten = 10
    case fifteen = 15
    case twenty = 20
    case twentyFive = 25
    case thirty = 30

    var id: Int { rawValue }

    var displayName: String { "\(rawValue)%" }

    static let `default`: LowBatteryThreshold = .twenty
}

/// Per-device low-battery alert settings.
struct LowBatteryPreferences: Codable, Equatable {
    /// Master switch for all low-battery notifications.
    var isEnabled: Bool = false
    /// Device IDs that should receive alerts when the master switch is on.
    var enabledDeviceIDs: [String] = []
    /// Desired alert level per device (5…30 in steps of 5). Missing → default.
    var thresholdsByDeviceID: [String: Int] = [:]

    func isDeviceEnabled(_ id: String) -> Bool {
        enabledDeviceIDs.contains(id)
    }

    func threshold(for id: String) -> LowBatteryThreshold {
        if let raw = thresholdsByDeviceID[id],
           let value = LowBatteryThreshold(rawValue: raw) {
            return value
        }
        return .default
    }

    mutating func setDeviceEnabled(_ id: String, enabled: Bool) {
        if enabled {
            if !enabledDeviceIDs.contains(id) {
                enabledDeviceIDs.append(id)
            }
            if thresholdsByDeviceID[id] == nil {
                thresholdsByDeviceID[id] = LowBatteryThreshold.default.rawValue
            }
        } else {
            enabledDeviceIDs.removeAll { $0 == id }
        }
    }

    mutating func setThreshold(_ threshold: LowBatteryThreshold, for id: String) {
        thresholdsByDeviceID[id] = threshold.rawValue
    }
}
