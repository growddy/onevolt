import SwiftUI
import Combine
import WidgetKit

/// Centralized observable state for the whole app (PRD §7).
///
/// It merges two data sources:
///  1. Real battery readings from `BluetoothManager` (CoreBluetooth GATT
///     Battery Service, 0x180F / 0x2A19) for BLE devices that expose it.
///  2. A small set of sample devices, so the list and widget preview are
///     never empty on devices/simulators without matching BLE hardware.
@MainActor
final class DeviceStore: ObservableObject {

    @Published private(set) var devices: [Device] = []
    @Published var preferences: WidgetPreferences {
        didSet { persistPreferences() }
    }
    @Published var showSampleDevices: Bool {
        didSet {
            UserDefaults.standard.set(showSampleDevices, forKey: Self.sampleKey)
            rebuild()
        }
    }

    private let bluetooth = BluetoothManager()
    private var cancellables = Set<AnyCancellable>()

    private static let prefsKey = "onevolt.preferences"
    private static let sampleKey = "onevolt.showSample"
    private static let appGroup = "group.growddydev.OneVolt"
    private static let widgetSnapshotKey = "onevolt.widgetSnapshot"

    init() {
        // Load persisted preferences.
        if let data = UserDefaults.standard.data(forKey: Self.prefsKey),
           let decoded = try? JSONDecoder().decode(WidgetPreferences.self, from: data) {
            self.preferences = decoded
        } else {
            self.preferences = WidgetPreferences()
        }

        if UserDefaults.standard.object(forKey: Self.sampleKey) == nil {
            self.showSampleDevices = true // helpful default the first time
        } else {
            self.showSampleDevices = UserDefaults.standard.bool(forKey: Self.sampleKey)
        }

        // React to live Bluetooth updates.
        bluetooth.$devices
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.rebuild() }
            .store(in: &cancellables)

        rebuild()
    }

    // MARK: - Scanning

    var bluetoothState: BluetoothManager.State { bluetooth.state }

    func startScanning() { bluetooth.startScanning() }
    func stopScanning()  { bluetooth.stopScanning() }

    // MARK: - Sorting (PRD §3 "Sorting Logic")

    /// Connected devices first, then disconnected — alphabetical within each.
    private func sorted(_ input: [Device]) -> [Device] {
        input.sorted { a, b in
            if a.isOnline != b.isOnline { return a.isOnline && !b.isOnline }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    private func rebuild() {
        var merged = bluetooth.devices
        if showSampleDevices {
            merged.append(contentsOf: SampleData.devices)
        }
        // De-dupe by id (real data wins over samples with the same id).
        var seen = Set<String>()
        let unique = merged.filter { seen.insert($0.id).inserted }
        devices = sorted(unique)
        persistWidgetSnapshot()
    }

    var connectedDevices: [Device] { devices.filter { $0.isOnline } }
    var disconnectedDevices: [Device] { devices.filter { !$0.isOnline } }

    // MARK: - Widget selection (max 3, PRD §5)

    func isSelected(_ key: String) -> Bool {
        preferences.selectedKeys.contains(key)
    }

    var selectionIsFull: Bool {
        preferences.selectedKeys.count >= WidgetPreferences.maxSelection
    }

    func toggleSelection(_ key: String) {
        if let idx = preferences.selectedKeys.firstIndex(of: key) {
            preferences.selectedKeys.remove(at: idx)
        } else if !selectionIsFull {
            preferences.selectedKeys.append(key)
        }
    }

    /// The (device, reading) pairs chosen for the widget, in selection order.
    var widgetSelection: [(device: Device, reading: BatteryReading)] {
        preferences.selectedKeys.compactMap { key in
            for device in devices {
                for reading in device.selectableReadings
                where device.selectionKey(for: reading) == key {
                    return (device, reading)
                }
            }
            return nil
        }
    }

    // MARK: - Persistence

    private func persistPreferences() {
        if let data = try? JSONEncoder().encode(preferences) {
            UserDefaults.standard.set(data, forKey: Self.prefsKey)
        }
        persistWidgetSnapshot()
    }

    private func persistWidgetSnapshot() {
        let batteries = widgetSelection.map { device, reading in
            SharedWidgetBattery(
                id: device.selectionKey(for: reading),
                name: device.name,
                symbolName: device.kind.symbolName,
                side: reading.side?.rawValue,
                status: reading.status.rawValue,
                level: reading.level,
                isCharging: reading.isCharging
            )
        }
        let snapshot = SharedWidgetSnapshot(
            batteries: batteries,
            ringColor: preferences.ringColor.rawValue,
            appearance: preferences.appearance.rawValue
        )

        guard
            let data = try? JSONEncoder().encode(snapshot),
            let defaults = UserDefaults(suiteName: Self.appGroup)
        else { return }

        defaults.set(data, forKey: Self.widgetSnapshotKey)
        WidgetCenter.shared.reloadTimelines(ofKind: "OneVoltWidget")
    }
}

private struct SharedWidgetBattery: Codable {
    let id: String
    let name: String
    let symbolName: String
    let side: String?
    let status: String
    let level: Int?
    let isCharging: Bool
}

private struct SharedWidgetSnapshot: Codable {
    let batteries: [SharedWidgetBattery]
    let ringColor: String
    let appearance: String
}
