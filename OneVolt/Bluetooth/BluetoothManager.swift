import Foundation
import CoreBluetooth
import Combine

/// Reads battery levels from Bluetooth LE peripherals that expose the
/// standard GATT Battery Service (`0x180F` / `0x2A19`).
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

    private var tracked: [UUID: CBPeripheral] = [:]
    private var levels: [UUID: Int] = [:]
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

    private func drop(_ peripheral: CBPeripheral, reject: Bool = false) {
        let id = peripheral.identifier
        tracked.removeValue(forKey: id)
        levels.removeValue(forKey: id)
        lastSeen.removeValue(forKey: id)
        confirmedBattery.remove(id)
        connecting.remove(id)
        if reject { rejected.insert(id) }
        if peripheral.state == .connected || peripheral.state == .connecting {
            central.cancelPeripheralConnection(peripheral)
        }
        publish()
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
            let reading = BatteryReading(
                side: nil,
                status: connected ? .connected : .disconnected,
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

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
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
        connecting.remove(peripheral.identifier)
        drop(peripheral, reject: true)
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        lastSeen[peripheral.identifier] = Date()
        connecting.remove(peripheral.identifier)
        publish()
        if confirmedBattery.contains(peripheral.identifier) || levels[peripheral.identifier] != nil {
            adopt(peripheral)
        }
    }
}

// MARK: - CBPeripheralDelegate

extension BluetoothManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil, let services = peripheral.services else {
            drop(peripheral, reject: true)
            return
        }

        guard let service = services.first(where: { $0.uuid == batteryService }) else {
            drop(peripheral, reject: true)
            return
        }

        confirmedBattery.insert(peripheral.identifier)
        peripheral.discoverCharacteristics([batteryLevelCharacteristic], for: service)
        publish()
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        guard let characteristics = service.characteristics else { return }
        for characteristic in characteristics where characteristic.uuid == batteryLevelCharacteristic {
            peripheral.readValue(for: characteristic)
            if characteristic.properties.contains(.notify) {
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard characteristic.uuid == batteryLevelCharacteristic,
              let data = characteristic.value, let byte = data.first else { return }
        levels[peripheral.identifier] = Int(byte)
        confirmedBattery.insert(peripheral.identifier)
        publish()
    }
}
