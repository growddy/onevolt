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
    @Published var appTheme: AppTheme {
        didSet {
            UserDefaults.standard.set(appTheme.rawValue, forKey: Self.appThemeKey)
        }
    }
    @Published var lowBatteryPreferences: LowBatteryPreferences {
        didSet {
            persistLowBatteryPreferences()
            evaluateLowBatteryAlerts()
        }
    }

    private let bluetooth = BluetoothManager()
    private var cancellables = Set<AnyCancellable>()
    private var widgetReloadTask: Task<Void, Never>?
    private var lastPublishedCatalogIDs: [String] = []
    private var lastPublishedNameSignature: String = ""
    private var customNames: [String: String] = [:]
    private var customKinds: [String: DeviceKind] = [:]
    /// Last-known BLE devices kept after disconnect so the list and widget
    /// still show them under Disconnected.
    private var rememberedDevices: [String: Device] = [:]

    private static let prefsKey = "onevolt.preferences"
    private static let sampleKey = "onevolt.showSample"
    private static let appThemeKey = "onevolt.appTheme"
    private static let customNamesKey = "onevolt.customDeviceNames"
    private static let customKindsKey = "onevolt.customDeviceKinds"
    private static let rememberedKey = "onevolt.rememberedDevices"
    private static let lowBatteryKey = "onevolt.lowBatteryPreferences"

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

        if let raw = UserDefaults.standard.string(forKey: Self.appThemeKey),
           let theme = AppTheme(rawValue: raw) {
            self.appTheme = theme
        } else {
            self.appTheme = .system
        }

        if let data = UserDefaults.standard.data(forKey: Self.customNamesKey),
           let decoded = try? JSONDecoder().decode([String: String].self, from: data) {
            customNames = decoded
        }

        if let data = UserDefaults.standard.data(forKey: Self.customKindsKey),
           let decoded = try? JSONDecoder().decode([String: DeviceKind].self, from: data) {
            customKinds = decoded
        }

        if let data = UserDefaults.standard.data(forKey: Self.rememberedKey),
           let decoded = try? JSONDecoder().decode([String: Device].self, from: data) {
            rememberedDevices = decoded
        }

        if let data = UserDefaults.standard.data(forKey: Self.lowBatteryKey),
           let decoded = try? JSONDecoder().decode(LowBatteryPreferences.self, from: data) {
            self.lowBatteryPreferences = decoded
        } else {
            self.lowBatteryPreferences = LowBatteryPreferences()
        }

        bluetooth.$devices
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.rebuild() }
            .store(in: &cancellables)

        rebuild()
    }

    // MARK: - Low battery alerts

    func setLowBatteryAlert(enabled: Bool, for deviceID: String) {
        var prefs = lowBatteryPreferences
        prefs.setDeviceEnabled(deviceID, enabled: enabled)
        lowBatteryPreferences = prefs
        if enabled {
            LowBatteryNotifier.shared.requestAuthorizationIfNeeded()
        }
    }

    func setLowBatteryThreshold(_ threshold: LowBatteryThreshold, for deviceID: String) {
        var prefs = lowBatteryPreferences
        prefs.setThreshold(threshold, for: deviceID)
        lowBatteryPreferences = prefs
    }

    private func evaluateLowBatteryAlerts() {
        LowBatteryNotifier.shared.evaluate(
            devices: devices,
            preferences: lowBatteryPreferences
        )
    }

    // MARK: - Scanning

    var bluetoothState: BluetoothManager.State { bluetooth.state }

    func startScanning() { bluetooth.startScanning() }
    func stopScanning()  { bluetooth.stopScanning() }

    // MARK: - Customize (name + icon)

    func customName(for id: String) -> String? {
        customNames[id]
    }

    func customKind(for id: String) -> DeviceKind? {
        customKinds[id]
    }

    func hasCustomization(for id: String) -> Bool {
        customNames[id] != nil || customKinds[id] != nil
    }

    func naturalName(for id: String) -> String? {
        sourceDevice(id: id)?.name
    }

    func naturalKind(for id: String) -> DeviceKind? {
        sourceDevice(id: id)?.kind
    }

    func updateDevice(id: String, name: String, kind: DeviceKind) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let naturalName = naturalName(for: id)
        let naturalKind = naturalKind(for: id) ?? kind

        if trimmed.isEmpty || trimmed == naturalName {
            customNames.removeValue(forKey: id)
        } else {
            customNames[id] = trimmed
        }

        if kind == naturalKind {
            customKinds.removeValue(forKey: id)
        } else {
            customKinds[id] = kind
        }

        persistCustomNames()
        persistCustomKinds()
        rebuild()
    }

    func clearCustomization(for id: String) {
        customNames.removeValue(forKey: id)
        customKinds.removeValue(forKey: id)
        persistCustomNames()
        persistCustomKinds()
        rebuild()
    }

    private func sourceDevice(id: String) -> Device? {
        if let device = bluetooth.devices.first(where: { $0.id == id }) {
            return device
        }
        if let device = rememberedDevices[id] {
            return device
        }
        if showSampleDevices {
            return SampleData.devices.first(where: { $0.id == id })
        }
        return nil
    }

    // MARK: - Sorting (PRD §3 "Sorting Logic")

    private func sorted(_ input: [Device]) -> [Device] {
        input.sorted { a, b in
            if a.isOnline != b.isOnline { return a.isOnline && !b.isOnline }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    private func rebuild() {
        let sampleIDs = Set(SampleData.devices.map(\.id))
        let liveByID = Dictionary(uniqueKeysWithValues: bluetooth.devices.map { ($0.id, $0) })

        var mergedByID: [String: Device] = [:]

        // Remembered devices that are not live stay visible as disconnected.
        for (id, device) in rememberedDevices where liveByID[id] == nil {
            mergedByID[id] = device.markedDisconnected()
        }

        // Live BLE readings always win.
        for (id, device) in liveByID {
            mergedByID[id] = device
        }

        if showSampleDevices {
            for device in SampleData.devices where mergedByID[device.id] == nil {
                mergedByID[device.id] = device
            }
        }

        // Persist natural (pre-customization) BLE devices only.
        for (id, device) in mergedByID where !sampleIDs.contains(id) {
            rememberedDevices[id] = device
        }
        persistRememberedDevices()

        let customized = mergedByID.values.map { device -> Device in
            var copy = device
            if let custom = customNames[device.id], !custom.isEmpty {
                copy.name = custom
            }
            if let kind = customKinds[device.id] {
                copy.kind = kind
            }
            return copy
        }
        devices = sorted(customized)
        persistWidgetCatalog()
        evaluateLowBatteryAlerts()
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

    private func persistCustomKinds() {
        if let data = try? JSONEncoder().encode(customKinds) {
            UserDefaults.standard.set(data, forKey: Self.customKindsKey)
        }
    }

    private func persistRememberedDevices() {
        if let data = try? JSONEncoder().encode(rememberedDevices) {
            UserDefaults.standard.set(data, forKey: Self.rememberedKey)
        }
    }

    private func persistPreferences() {
        if let data = try? JSONEncoder().encode(preferences) {
            UserDefaults.standard.set(data, forKey: Self.prefsKey)
        }
        persistWidgetCatalog()
    }

    private func persistLowBatteryPreferences() {
        if let data = try? JSONEncoder().encode(lowBatteryPreferences) {
            UserDefaults.standard.set(data, forKey: Self.lowBatteryKey)
        }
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
        let nameSignature = batteries.map { "\($0.id)|\($0.name)|\($0.symbolName)" }.joined(separator: ";")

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
