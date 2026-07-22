import AppIntents
import WidgetKit

/// Selectable device for widget configuration. Uses stable `id`s so the
/// Home Screen picker doesn't dismiss when battery levels refresh.
struct WidgetDeviceEntity: AppEntity, Identifiable {
    let id: String
    let title: String

    /// Sentinel so each slot can be cleared (stop tracking that device).
    static let clearID = "__none__"
    static let none = WidgetDeviceEntity(id: clearID, title: "None")

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Device")
    static var defaultQuery = WidgetDeviceEntityQuery()

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)")
    }

    var isClear: Bool { id == Self.clearID }
}

struct WidgetDeviceEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [WidgetDeviceEntity] {
        let catalog = SharedWidgetCatalog.load()
        return identifiers.compactMap { id in
            if id == WidgetDeviceEntity.clearID {
                return WidgetDeviceEntity.none
            }
            if let battery = catalog.battery(for: id) {
                return WidgetDeviceEntity(id: battery.id, title: battery.displayName)
            }
            // Keep previously selected devices resolvable even if they left the catalog.
            return WidgetDeviceEntity(id: id, title: id)
        }
    }

    func suggestedEntities() async throws -> [WidgetDeviceEntity] {
        let devices = SharedWidgetCatalog.load().batteries.map {
            WidgetDeviceEntity(id: $0.id, title: $0.displayName)
        }
        return [WidgetDeviceEntity.none] + devices
    }

    func defaultResult() async -> WidgetDeviceEntity? {
        WidgetDeviceEntity.none
    }
}

struct ConfigurationAppIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Battery Levels"
    static var description = IntentDescription("Choose which devices appear on this widget.")

    @Parameter(title: "Device 1")
    var device1: WidgetDeviceEntity?

    @Parameter(title: "Device 2")
    var device2: WidgetDeviceEntity?

    @Parameter(title: "Device 3")
    var device3: WidgetDeviceEntity?

    @Parameter(title: "Device 4")
    var device4: WidgetDeviceEntity?

    static var parameterSummary: some ParameterSummary {
        Summary {
            \.$device1
            \.$device2
            \.$device3
            \.$device4
        }
    }

    /// Stable device ids chosen for this widget instance (cleared slots omitted).
    var selectedIDs: [String] {
        [device1, device2, device3, device4].compactMap { entity in
            guard let entity, !entity.isClear else { return nil }
            return entity.id
        }
    }
}
