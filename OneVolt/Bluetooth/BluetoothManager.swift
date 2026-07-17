import Foundation
import CoreBluetooth
import Combine

/// Reads REAL battery levels from Bluetooth LE peripherals that expose the
/// standard GATT Battery Service.
///
///   Battery Service            UUID 0x180F
///   Battery Level characteristic UUID 0x2A19  (1 byte, 0...100 %)
///
/// Note on scope: Apple does not provide a public API to read the battery of
/// AirPods or classic Bluetooth accessories from a third-party app. Only BLE
/// devices that advertise / expose the standard Battery Service can be read
/// here. Those still-limited-but-real readings are surfaced live below.
final class BluetoothManager: NSObject, ObservableObject {

    enum State: String {
        case unknown, resetting, unsupported, unauthorized, poweredOff, poweredOn, scanning
    }

    @Published private(set) var devices: [Device] = []
    @Published private(set) var state: State = .unknown

    private var central: CBCentralManager!
    private let batteryService = CBUUID(string: "180F")
    private let batteryLevel  = CBUUID(string: "2A19")

    /// Keep strong references to connected peripherals while we read them.
    private var tracked: [UUID: CBPeripheral] = [:]
    private var levels: [UUID: Int] = [:]
    private var lastSeen: [UUID: Date] = [:]

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: nil)
    }

    func startScanning() {
        guard central.state == .poweredOn else { return }
        state = .scanning
        central.scanForPeripherals(withServices: [batteryService],
                                   options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
    }

    func stopScanning() {
        guard central.state == .poweredOn else { return }
        central.stopScan()
        state = .poweredOn
    }

    // MARK: - Publishing

    private func publish() {
        let mapped: [Device] = tracked.values.map { peripheral in
            let id = peripheral.identifier.uuidString
            let name = peripheral.name ?? "Bluetooth Device"
            let level = levels[peripheral.identifier]
            let connected = peripheral.state == .connected
            let reading = BatteryReading(
                side: nil,
                status: connected ? .connected : .disconnected,
                level: level,
                lastConnected: connected ? nil : lastSeen[peripheral.identifier]
            )
            return Device(id: id, name: name, kind: kind(for: name), readings: [reading])
        }
        let snapshot = mapped
        DispatchQueue.main.async { [weak self] in
            self?.devices = snapshot
        }
    }

    private func kind(for name: String) -> DeviceKind {
        let n = name.lowercased()
        if n.contains("pod") || n.contains("buds") || n.contains("earbud") { return .earbuds }
        if n.contains("headphone") || n.contains("phones") || n.contains("beats") { return .headphones }
        if n.contains("mouse") { return .mouse }
        if n.contains("keyboard") { return .keyboard }
        if n.contains("pencil") || n.contains("stylus") || n.contains("pen") { return .stylus }
        if n.contains("speaker") || n.contains("homepod") { return .speaker }
        if n.contains("watch") { return .watch }
        return .generic
    }
}

// MARK: - CBCentralManagerDelegate

extension BluetoothManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:    state = .poweredOn; startScanning()
        case .poweredOff:   state = .poweredOff
        case .resetting:    state = .resetting
        case .unauthorized: state = .unauthorized
        case .unsupported:  state = .unsupported
        default:            state = .unknown
        }
    }

    func centralManager(_ central: CBCentralManager,
                        didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any],
                        rssi RSSI: NSNumber) {
        tracked[peripheral.identifier] = peripheral
        lastSeen[peripheral.identifier] = Date()
        central.connect(peripheral, options: nil)
        publish()
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.delegate = self
        peripheral.discoverServices([batteryService])
        publish()
    }

    func centralManager(_ central: CBCentralManager,
                        didDisconnectPeripheral peripheral: CBPeripheral,
                        error: Error?) {
        lastSeen[peripheral.identifier] = Date()
        publish()
        // Re-connect attempts keep the battery reading fresh.
        central.connect(peripheral, options: nil)
    }
}

// MARK: - CBPeripheralDelegate

extension BluetoothManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        for service in services where service.uuid == batteryService {
            peripheral.discoverCharacteristics([batteryLevel], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didDiscoverCharacteristicsFor service: CBService,
                    error: Error?) {
        guard let characteristics = service.characteristics else { return }
        for characteristic in characteristics where characteristic.uuid == batteryLevel {
            peripheral.readValue(for: characteristic)
            // Subscribe for live updates when the device supports notifications.
            if characteristic.properties.contains(.notify) {
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didUpdateValueFor characteristic: CBCharacteristic,
                    error: Error?) {
        guard characteristic.uuid == batteryLevel,
              let data = characteristic.value, let byte = data.first else { return }
        levels[peripheral.identifier] = Int(byte)
        publish()
    }
}
