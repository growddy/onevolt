import Foundation
import UserNotifications

/// Requests permission and posts local notifications when a device
/// battery drops to or below its configured threshold.
@MainActor
final class LowBatteryNotifier {
    static let shared = LowBatteryNotifier()

    private static let categoryID = "onevolt.lowBattery"
    private static let alertedKey = "onevolt.lowBattery.alerted"

    /// Device IDs currently in a "already alerted for this dip" state.
    private var alertedDeviceIDs: Set<String>

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.alertedKey),
           let decoded = try? JSONDecoder().decode([String].self, from: data) {
            alertedDeviceIDs = Set(decoded)
        } else {
            alertedDeviceIDs = []
        }
    }

    func requestAuthorizationIfNeeded() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        }
    }

    /// Evaluate current device readings against preferences and notify as needed.
    func evaluate(devices: [Device], preferences: LowBatteryPreferences) {
        guard preferences.isEnabled else {
            clearAllAlerted()
            return
        }

        var stillAlerted = alertedDeviceIDs

        for device in devices {
            guard preferences.isDeviceEnabled(device.id) else {
                stillAlerted.remove(device.id)
                continue
            }

            let threshold = preferences.threshold(for: device.id).rawValue
            guard let level = reportableLevel(for: device) else {
                // Unknown / charging — don't hold an alerted latch forever.
                if device.readings.contains(where: { $0.isCharging }) {
                    stillAlerted.remove(device.id)
                }
                continue
            }

            if level > threshold {
                stillAlerted.remove(device.id)
                continue
            }

            // At or below threshold — notify once per dip.
            if !stillAlerted.contains(device.id) {
                postNotification(for: device, level: level, threshold: threshold)
                stillAlerted.insert(device.id)
            }
        }

        // Drop latches for devices that disappeared from the list.
        let liveIDs = Set(devices.map(\.id))
        stillAlerted = stillAlerted.filter { liveIDs.contains($0) }

        if stillAlerted != alertedDeviceIDs {
            alertedDeviceIDs = stillAlerted
            persistAlerted()
        }
    }

    // MARK: - Helpers

    /// Lowest non-nil level among non-charging readings. Charging devices skip alerts.
    private func reportableLevel(for device: Device) -> Int? {
        let candidates = device.visibleReadings.filter { !$0.isCharging }
        guard !candidates.isEmpty else { return nil }
        let levels = candidates.compactMap(\.level)
        return levels.min()
    }

    private func postNotification(for device: Device, level: Int, threshold: Int) {
        let content = UNMutableNotificationContent()
        content.title = "Low Battery"
        content.body = "\(device.name) is at \(level)% (alert at \(threshold)%)."
        content.sound = .default
        content.categoryIdentifier = Self.categoryID
        content.threadIdentifier = device.id

        let request = UNNotificationRequest(
            identifier: "low-battery.\(device.id).\(Date().timeIntervalSince1970)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    private func clearAllAlerted() {
        guard !alertedDeviceIDs.isEmpty else { return }
        alertedDeviceIDs = []
        persistAlerted()
    }

    private func persistAlerted() {
        let list = Array(alertedDeviceIDs)
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: Self.alertedKey)
        }
    }
}
