import Foundation
import Combine
import CoreBluetooth

/// Tracks Apple Continuity proximity advertisements as `Device` rows.
///
/// Kept separate from GATT probing: this path never connects — it only
/// sniffs manufacturer data that `ContinuityProximityParser` understands.
///
/// Identity uses the Continuity model ID (not the rotating BLE address), so
/// one logical pair survives address randomization. Two identical models
/// nearby will collapse into a single row.
final class AppleProximityBatteryTracker: ObservableObject {

    @Published private(set) var devices: [Device] = []

    /// Drop to disconnected when no proximity ads arrive for this long
    /// (lid closed / out of range).
    var staleInterval: TimeInterval = 35

    private struct Entry {
        var device: Device
        var lastSeen: Date
    }

    private var entries: [String: Entry] = [:]
    private var pruneTimer: Timer?
    private var loggedAppleHexSamples = 0
    private var appleAdCount = 0
    private var proximityHitCount = 0

    init() {
        pruneTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            self?.pruneStale()
        }
    }

    deinit {
        pruneTimer?.invalidate()
    }

    /// - Returns: `true` when the advertisement is Apple Continuity manufacturer
    ///   data (caller should skip GATT probing for that peripheral).
    @discardableResult
    func ingest(
        advertisementData: [String: Any],
        rssi: NSNumber
    ) -> Bool {
        guard let raw = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data else {
            return false
        }
        guard ContinuityProximityParser.isAppleContinuityAdvertisement(raw) else {
            return false
        }

        appleAdCount += 1
        // First dozen Apple payloads + periodic heartbeat → Xcode console.
        if loggedAppleHexSamples < 12 || appleAdCount % 50 == 0 {
            loggedAppleHexSamples += 1
            print("[OneVolt] Apple mfg #\(appleAdCount) rssi=\(rssi.intValue) hex=\(ContinuityProximityParser.hexString(raw))")
        }

        guard ContinuityProximityParser.isProximityPairingAdvertisement(raw) else {
            if loggedAppleHexSamples <= 12 {
                let type = raw.count > 2 ? String(format: "0x%02X", raw[2]) : "?"
                print("[OneVolt] Apple Continuity (not proximity 0x07), type=\(type)")
            }
            return true
        }

        proximityHitCount += 1
        guard let reading = ContinuityProximityParser.parse(manufacturerData: raw) else {
            print("[OneVolt] Proximity 0x07 seen but parse failed (#\(proximityHitCount))")
            return true
        }

        let id = Self.deviceID(modelID: reading.modelID)
        let device = Self.makeDevice(id: id, reading: reading, name: reading.displayName)
        entries[id] = Entry(device: device, lastSeen: Date())
        print("[OneVolt] Proximity devices online: \(entries.count) (latest \(device.name))")
        publish()
        return true
    }

    func markBluetoothUnavailable() {
        guard !entries.isEmpty else { return }
        let now = Date()
        for key in entries.keys {
            guard var entry = entries[key] else { continue }
            entry.device = entry.device.markedDisconnected(at: now)
            entry.lastSeen = .distantPast
            entries[key] = entry
        }
        publish()
    }

    private func pruneStale() {
        let cutoff = Date().addingTimeInterval(-staleInterval)
        var changed = false
        for (id, entry) in entries {
            guard entry.lastSeen < cutoff, entry.device.isOnline else { continue }
            var next = entry
            next.device = entry.device.markedDisconnected(at: entry.lastSeen)
            entries[id] = next
            changed = true
        }
        if changed { publish() }
    }

    private func publish() {
        let snapshot = entries.values.map(\.device).sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        DispatchQueue.main.async { [weak self] in
            self?.devices = snapshot
        }
    }

    static func deviceID(modelID: UInt16) -> String {
        String(format: "continuity.%04X", modelID)
    }

    private static func makeDevice(
        id: String,
        reading: ContinuityProximityReading,
        name: String
    ) -> Device {
        func row(side: PairedSide?, level: Int?, charging: Bool, component: String) -> BatteryReading {
            // Receiving a proximity frame means the accessory is advertising —
            // keep it online even when nibbles are 0xF (encrypted / unavailable).
            let status: DeviceStatus = charging ? .charging : .connected
            return BatteryReading(
                id: stableReadingID(deviceID: id, component: component),
                side: side,
                status: status,
                level: level
            )
        }

        var readings: [BatteryReading]

        if reading.deviceKind == .headphones {
            // AirPods Max / single-cell — one percentage.
            let level = reading.leftLevel ?? reading.rightLevel ?? reading.caseLevel
            let charging = reading.isLeftCharging || reading.isRightCharging || reading.isCaseCharging
            readings = [row(side: nil, level: level, charging: charging, component: "S")]
        } else {
            readings = [
                row(side: .left, level: reading.leftLevel, charging: reading.isLeftCharging, component: "L"),
                row(side: .right, level: reading.rightLevel, charging: reading.isRightCharging, component: "R"),
                row(
                    side: .chargingCase,
                    level: reading.caseLevel,
                    charging: reading.isCaseCharging,
                    component: "C"
                )
            ]
        }

        return Device(
            id: id,
            name: name,
            kind: reading.deviceKind,
            readings: readings
        )
    }

    /// Stable IDs so Continuity ad floods don't reset SwiftUI identity every tick.
    private static func stableReadingID(deviceID: String, component: String) -> UUID {
        let s = "\(deviceID)#\(component)"
        var bytes = [UInt8](repeating: 0, count: 16)
        for (i, u) in s.utf8.enumerated() {
            bytes[i % 16] ^= u &* UInt8((i % 7) + 1)
        }
        bytes[6] = (bytes[6] & 0x0F) | 0x40
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }
}
