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
    private var widgetReloadTask: Task<Void, Never>?
    private var lastPublishedCatalogIDs: [String] = []
    private var lastPublishedNameSignature: String = ""
    private var customNames: [String: String] = [:]

    private static let prefsKey = "onevolt.preferences"
    private static let sampleKey = "onevolt.showSample"
    private static let customNamesKey = "onevolt.customDeviceNames"

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.prefsKey),
           let decoded = try? JSONDecoder().decode(WidgetPreferences.self, from: data) {
            self.preferences = decoded
        } else {
            self.preferences = WidgetPreferences()
        }

        if UserDefaults.standard.object(forKey: Self.sampleKey) == nil {
            self.showSampleDevices = true
        } else {
            self.showSampleDevices = UserDefaults.standard.bool(forKey: Self.sampleKey)
        }

        if let data = UserDefaults.standard.data(forKey: Self.customNamesKey),
           let decoded = try? JSONDecoder().decode([String: String].self, from: data) {
            customNames = decoded
        }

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

    // MARK: - Rename

    func customName(for id: String) -> String? {
        customNames[id]
    }

    func renameDevice(id: String, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            customNames.removeValue(forKey: id)
        } else {
            customNames[id] = trimmed
        }
        persistCustomNames()
        rebuild()
    }

    func clearCustomName(for id: String) {
        customNames.removeValue(forKey: id)
        persistCustomNames()
        rebuild()
    }

    // MARK: - Sorting (PRD §3 "Sorting Logic")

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
        var seen = Set<String>()
        let unique = merged.filter { seen.insert($0.id).inserted }
        let named = unique.map { device -> Device in
            guard let custom = customNames[device.id], !custom.isEmpty else { return device }
            var copy = device
            copy.name = custom
            return copy
        }
        devices = sorted(named)
        persistWidgetCatalog()
    }

    var connectedDevices: [Device] { devices.filter { $0.isOnline } }
    var disconnectedDevices: [Device] { devices.filter { !$0.isOnline } }

    /// All selectable battery rows for in-app previews.
    var selectableRows: [(key: String, device: Device, reading: BatteryReading)] {
        devices.flatMap { device in
            device.selectableReadings.map { reading in
                (key: device.selectionKey(for: reading), device: device, reading: reading)
            }
        }
    }

    // MARK: - Persistence

    private func persistCustomNames() {
        if let data = try? JSONEncoder().encode(customNames) {
            UserDefaults.standard.set(data, forKey: Self.customNamesKey)
        }
    }

    private func persistPreferences() {
        if let data = try? JSONEncoder().encode(preferences) {
            UserDefaults.standard.set(data, forKey: Self.prefsKey)
        }
        persistWidgetCatalog()
    }

    /// Publishes the full live device catalog so each home-screen widget
    /// instance can pick its own devices and resolve fresh battery levels.
    private func persistWidgetCatalog() {
        let batteries = selectableRows.map { key, device, reading in
            SharedWidgetBattery(
                id: key,
                name: device.name,
                symbolName: device.kind.symbolName,
                side: reading.side?.rawValue,
                status: reading.status.rawValue,
                level: reading.level,
                isCharging: reading.isCharging
            )
        }

        let ring = preferences.ringColor.rawValue
        let appearance = preferences.appearance.rawValue
        let ids = batteries.map(\.id)
        let nameSignature = batteries.map { "\($0.id)|\($0.name)" }.joined(separator: ";")

        WidgetSharedStorage.saveStyle(ringColor: ring, appearance: appearance)

        SharedWidgetCatalog(
            batteries: batteries,
            defaultRingColor: ring,
            defaultAppearance: appearance
        ).save()

        // Avoid slamming WidgetKit on every BLE level tick — that dismisses
        // the Home Screen "Select device" picker while options refresh.
        let idsChanged = ids != lastPublishedCatalogIDs
        let namesChanged = nameSignature != lastPublishedNameSignature
        lastPublishedCatalogIDs = ids
        lastPublishedNameSignature = nameSignature
        scheduleWidgetReload(immediate: idsChanged || namesChanged)
    }

    private func scheduleWidgetReload(immediate: Bool) {
        widgetReloadTask?.cancel()
        if immediate {
            WidgetCenter.shared.reloadAllTimelines()
            return
        }
        widgetReloadTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled else { return }
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
