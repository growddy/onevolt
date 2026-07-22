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
/// devices that expose the standard Battery Service can be read here.
final class BluetoothManager: NSObject, ObservableObject {

    enum State: String {
        case unknown, resetting, unsupported, unauthorized, poweredOff, poweredOn, scanning
    }

    @Published private(set) var devices: [Device] = []
    @Published private(set) var state: State = .unknown

    private var central: CBCentralManager!
    private let batteryService = CBUUID(string: "180F")
    private let batteryLevel = CBUUID(string: "2A19")

    private var tracked: [UUID: CBPeripheral] = [:]
    private var levels: [UUID: Int] = [:]
    private var lastSeen: [UUID: Date] = [:]
    private var confirmedBattery: Set<UUID> = []
    private var connecting: Set<UUID> = []

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: nil)
    }

    func startScanning() {
        guard central.state == .poweredOn else { return }
        state = .scanning

        // Already-connected system BLE devices (often the fastest path).
        let connected = central.retrieveConnectedPeripherals(withServices: [batteryService])
        for peripheral in connected {
            adopt(peripheral)
        }

        // Broad scan: many accessories don't advertise 0x180F even when they support it.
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

    private func drop(_ peripheral: CBPeripheral) {
        let id = peripheral.identifier
        tracked.removeValue(forKey: id)
        levels.removeValue(forKey: id)
        lastSeen.removeValue(forKey: id)
        confirmedBattery.remove(id)
        connecting.remove(id)
        if peripheral.state == .connected || peripheral.state == .connecting {
            central.cancelPeripheralConnection(peripheral)
        }
        publish()
    }

    private func publish() {
        // Only surface peripherals that actually expose Battery Service (or already have a level).
        let mapped: [Device] = tracked.values.compactMap { peripheral in
            let id = peripheral.identifier
            guard confirmedBattery.contains(id) || levels[id] != nil else { return nil }

            let connected = peripheral.state == .connected
            let reading = BatteryReading(
                side: nil,
                status: connected ? .connected : .disconnected,
                level: levels[id],
                lastConnected: connected ? nil : lastSeen[id]
            )
            let name = peripheral.name ?? "Bluetooth Device"
            return Device(id: id.uuidString, name: name, kind: kind(for: name), readings: [reading])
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
        if n.contains("mouse") || n.contains("mx master") { return .mouse }
        if n.contains("keyboard") { return .keyboard }
        if n.contains("pencil") || n.contains("stylus") || n.contains("pen") { return .stylus }
        if n.contains("speaker") || n.contains("homepod") { return .speaker }
        if n.contains("watch") { return .watch }
        return .generic
    }

    private func shouldProbe(_ peripheral: CBPeripheral, advertisementData: [String: Any]) -> Bool {
        if tracked[peripheral.identifier] != nil { return false }

        let advertised = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        if advertised.contains(batteryService) { return true }

        let localName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let name = (peripheral.name ?? localName)?.trimmingCharacters(in: .whitespacesAndNewlines)
        // Named peripherals are much more likely to be user accessories (e.g. MX Master).
        return !(name?.isEmpty ?? true)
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
        guard shouldProbe(peripheral, advertisementData: advertisementData) else { return }
        adopt(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        connecting.remove(peripheral.identifier)
        peripheral.delegate = self
        peripheral.discoverServices([batteryService])
        publish()
    }

    func centralManager(_ central: CBCentralManager,
                        didFailToConnect peripheral: CBPeripheral,
                        error: Error?) {
        connecting.remove(peripheral.identifier)
        drop(peripheral)
    }

    func centralManager(_ central: CBCentralManager,
                        didDisconnectPeripheral peripheral: CBPeripheral,
                        error: Error?) {
        lastSeen[peripheral.identifier] = Date()
        connecting.remove(peripheral.identifier)
        publish()
        // Keep known battery devices fresh.
        if confirmedBattery.contains(peripheral.identifier) || levels[peripheral.identifier] != nil {
            adopt(peripheral)
        }
    }
}

// MARK: - CBPeripheralDelegate

extension BluetoothManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil, let services = peripheral.services else {
            drop(peripheral)
            return
        }

        guard let service = services.first(where: { $0.uuid == batteryService }) else {
            // Nearby BLE device without battery service — ignore.
            drop(peripheral)
            return
        }

        confirmedBattery.insert(peripheral.identifier)
        peripheral.discoverCharacteristics([batteryLevel], for: service)
        publish()
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didDiscoverCharacteristicsFor service: CBService,
                    error: Error?) {
        guard let characteristics = service.characteristics else { return }
        for characteristic in characteristics where characteristic.uuid == batteryLevel {
            peripheral.readValue(for: characteristic)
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
        confirmedBattery.insert(peripheral.identifier)
        publish()
    }
}
