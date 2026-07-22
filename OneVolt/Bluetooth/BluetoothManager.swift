import Foundation
import CoreBluetooth
import Combine

/// Reads battery levels from Bluetooth LE peripherals that expose the
/// standard GATT Battery Service (`0x180F`).
///
/// - Battery Level (`0x2A19`) — percentage
/// - Battery Level Status (`0x2BED`) — charge state (BAS 1.1)
/// - Battery Power State (`0x2A1A`) — legacy charge state
///
/// AirPods and many Apple accessories do not expose this service and cannot
/// be read via public APIs.
final class BluetoothManager: NSObject, ObservableObject {

    enum State: String {
        case unknown, resetting, unsupported, unauthorized, poweredOff, poweredOn, scanning
    }

    @Published private(set) var devices: [Device] = []
    @Published private(set) var state: State = .unknown

    private var central: CBCentralManager!
    private let batteryService = CBUUID(string: "180F")
    private let batteryLevelCharacteristic = CBUUID(string: "2A19")
    private let batteryLevelStatusCharacteristic = CBUUID(string: "2BED")
    private let batteryPowerStateCharacteristic = CBUUID(string: "2A1A")

    private var tracked: [UUID: CBPeripheral] = [:]
    private var levels: [UUID: Int] = [:]
    private var charging: [UUID: Bool] = [:]
    /// Prefer Battery Level Status (`0x2BED`) over legacy Power State (`0x2A1A`).
    private var hasLevelStatus: Set<UUID> = []
    private var lastSeen: [UUID: Date] = [:]
    private var confirmedBattery: Set<UUID> = []
    private var connecting: Set<UUID> = []
    private var rejected: Set<UUID> = []

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: nil)
    }

    func startScanning() {
        guard central.state == .poweredOn else { return }
        state = .scanning

        let connected = central.retrieveConnectedPeripherals(withServices: [batteryService])
        for peripheral in connected {
            adopt(peripheral)
        }

        central.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
        )
    }

    func stopScanning() {
        guard central.state == .poweredOn else { return }
        central.stopScan()
        state = .poweredOn
    }

    // MARK: - Tracking

    private func adopt(_ peripheral: CBPeripheral) {
        let id = peripheral.identifier
        tracked[id] = peripheral
        lastSeen[id] = Date()

        switch peripheral.state {
        case .connected:
            connecting.remove(id)
            peripheral.delegate = self
            peripheral.discoverServices([batteryService])
            publish()
        case .connecting:
            break
        default:
            guard !connecting.contains(id) else { return }
            connecting.insert(id)
            central.connect(peripheral, options: nil)
            publish()
        }
    }

    private func hasBatteryData(_ id: UUID) -> Bool {
        confirmedBattery.contains(id) || levels[id] != nil
    }

    /// Removes a peripheral from tracking. Callers pass `reject: true` for
    /// probes that should not be retried (no Battery Service, etc.).
    private func drop(_ peripheral: CBPeripheral, reject: Bool = false) {
        let id = peripheral.identifier
        tracked.removeValue(forKey: id)
        levels.removeValue(forKey: id)
        charging.removeValue(forKey: id)
        hasLevelStatus.remove(id)
        lastSeen.removeValue(forKey: id)
        confirmedBattery.remove(id)
        connecting.remove(id)
        if reject { rejected.insert(id) }
        if peripheral.state == .connected || peripheral.state == .connecting {
            central.cancelPeripheralConnection(peripheral)
        }
        publish()
    }

    /// Keeps last-known battery devices visible as disconnected; rejects unknowns.
    private func markDisconnectedOrDrop(_ peripheral: CBPeripheral) {
        let id = peripheral.identifier
        if hasBatteryData(id) {
            connecting.remove(id)
            charging[id] = false
            lastSeen[id] = lastSeen[id] ?? Date()
            if peripheral.state == .connected || peripheral.state == .connecting {
                central.cancelPeripheralConnection(peripheral)
            }
            publish()
            return
        }
        drop(peripheral, reject: true)
    }

    private func shouldProbe(
        _ peripheral: CBPeripheral,
        advertisementData: [String: Any]
    ) -> Bool {
        let id = peripheral.identifier
        if tracked[id] != nil { return false }
        if rejected.contains(id) { return false }

        let advertised = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        if advertised.contains(batteryService) { return true }

        let localName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let name = (peripheral.name ?? localName)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return !(name?.isEmpty ?? true)
    }

    private func publish() {
        let mapped: [Device] = tracked.values.compactMap { peripheral in
            let id = peripheral.identifier
            guard confirmedBattery.contains(id) || levels[id] != nil else { return nil }

            let connected = peripheral.state == .connected
            let isCharging = connected && (charging[id] == true)
            let status: DeviceStatus
            if !connected {
                status = .disconnected
            } else if isCharging {
                status = .charging
            } else {
                status = .connected
            }

            let reading = BatteryReading(
                side: nil,
                status: status,
                level: levels[id],
                lastConnected: connected ? nil : lastSeen[id]
            )
            let name = peripheral.name ?? "Bluetooth Device"
            return Device(
                id: id.uuidString,
                name: name,
                kind: DeviceKind.inferred(from: name),
                readings: [reading]
            )
        }

        let snapshot = mapped
        DispatchQueue.main.async { [weak self] in
            self?.devices = snapshot
        }
    }

    // MARK: - Charge-state parsers

    /// Battery Level Status (`0x2BED`): Flags (1) + Power State (2, LE).
    /// Charge State lives in bits 5–6 of Power State; `0b01` = Charging.
    private static func isChargingFromLevelStatus(_ data: Data) -> Bool? {
        guard data.count >= 3 else { return nil }
        let powerState = UInt16(data[1]) | (UInt16(data[2]) << 8)
        let chargeState = (powerState >> 5) & 0b11
        return chargeState == 0b01
    }

    /// Legacy Battery Power State (`0x2A1A`): 1 octet.
    /// Charge State lives in bits 6–7; `0b01` = Charging.
    private static func isChargingFromPowerState(_ data: Data) -> Bool? {
        guard let byte = data.first else { return nil }
        let chargeState = (byte >> 6) & 0b11
        return chargeState == 0b01
    }
}

// MARK: - CBCentralManagerDelegate

extension BluetoothManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            state = .poweredOn
            startScanning()
        case .poweredOff:
            state = .poweredOff
            connecting.removeAll()
            for id in tracked.keys {
                charging[id] = false
                lastSeen[id] = lastSeen[id] ?? Date()
            }
            publish()
        case .resetting:    state = .resetting
        case .unauthorized: state = .unauthorized
        case .unsupported:  state = .unsupported
        default:            state = .unknown
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let id = peripheral.identifier
        // Reconnect known battery devices when they advertise again.
        if tracked[id] != nil, hasBatteryData(id) {
            if peripheral.state != .connected, !connecting.contains(id) {
                adopt(peripheral)
            }
            return
        }

        guard shouldProbe(peripheral, advertisementData: advertisementData) else { return }
        adopt(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        connecting.remove(peripheral.identifier)
        peripheral.delegate = self
        peripheral.discoverServices([batteryService])
        publish()
    }

    func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {
        let id = peripheral.identifier
        connecting.remove(id)
        // Keep devices we've already read a battery from — show as disconnected.
        if hasBatteryData(id) {
            charging[id] = false
            lastSeen[id] = lastSeen[id] ?? Date()
            publish()
            return
        }
        drop(peripheral, reject: true)
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        let id = peripheral.identifier
        lastSeen[id] = Date()
        connecting.remove(id)
        charging[id] = false
        publish()
        // One reconnect attempt while Bluetooth is available.
        if hasBatteryData(id), central.state == .poweredOn {
            adopt(peripheral)
        }
    }
}

// MARK: - CBPeripheralDelegate

extension BluetoothManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil, let services = peripheral.services else {
            markDisconnectedOrDrop(peripheral)
            return
        }

        guard let service = services.first(where: { $0.uuid == batteryService }) else {
            markDisconnectedOrDrop(peripheral)
            return
        }

        confirmedBattery.insert(peripheral.identifier)
        peripheral.discoverCharacteristics(
            [
                batteryLevelCharacteristic,
                batteryLevelStatusCharacteristic,
                batteryPowerStateCharacteristic
            ],
            for: service
        )
        publish()
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        guard let characteristics = service.characteristics else { return }
        for characteristic in characteristics {
            switch characteristic.uuid {
            case batteryLevelCharacteristic,
                 batteryLevelStatusCharacteristic,
                 batteryPowerStateCharacteristic:
                peripheral.readValue(for: characteristic)
                if characteristic.properties.contains(.notify)
                    || characteristic.properties.contains(.indicate) {
                    peripheral.setNotifyValue(true, for: characteristic)
                }
            default:
                break
            }
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil, let data = characteristic.value, !data.isEmpty else { return }
        let id = peripheral.identifier

        switch characteristic.uuid {
        case batteryLevelCharacteristic:
            levels[id] = Int(data[0])
            confirmedBattery.insert(id)
            publish()

        case batteryLevelStatusCharacteristic:
            if let value = Self.isChargingFromLevelStatus(data) {
                hasLevelStatus.insert(id)
                charging[id] = value
                publish()
            }

        case batteryPowerStateCharacteristic:
            // Prefer Battery Level Status when both are present.
            if !hasLevelStatus.contains(id),
               let value = Self.isChargingFromPowerState(data) {
                charging[id] = value
                publish()
            }

        default:
            break
        }
    }
}
