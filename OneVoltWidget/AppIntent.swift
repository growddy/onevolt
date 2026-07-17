import AppIntents
import WidgetKit

/// Builds the Edit Widget picker from the shared catalog.
/// Using `String` values (not AppEntity) so WidgetKit persists selections reliably.
struct BatteryDeviceOptionsProvider: DynamicOptionsProvider {
    func results() async throws -> [String] {
        SharedWidgetCatalog.load().batteries.map(\.displayName)
    }
}

enum WidgetRingColorAppEnum: String, AppEnum, CaseIterable {
    case green, blue, purple, orange, red

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Ring Color")
    static var caseDisplayRepresentations: [WidgetRingColorAppEnum: DisplayRepresentation] = [
        .green: "Green",
        .blue: "Blue",
        .purple: "Purple",
        .orange: "Orange",
        .red: "Red"
    ]
}

enum WidgetAppearanceAppEnum: String, AppEnum, CaseIterable {
    case system, light, dark

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Appearance")
    static var caseDisplayRepresentations: [WidgetAppearanceAppEnum: DisplayRepresentation] = [
        .system: "System",
        .light: "Light",
        .dark: "Dark"
    ]
}

struct ConfigurationAppIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Battery Levels"
    static var description = IntentDescription("Choose which devices appear on this widget.")

    @Parameter(title: "Device 1", optionsProvider: BatteryDeviceOptionsProvider())
    var device1: String?

    @Parameter(title: "Device 2", optionsProvider: BatteryDeviceOptionsProvider())
    var device2: String?

    @Parameter(title: "Device 3", optionsProvider: BatteryDeviceOptionsProvider())
    var device3: String?

    @Parameter(title: "Ring Color", default: .green)
    var ringColor: WidgetRingColorAppEnum

    @Parameter(title: "Appearance", default: .system)
    var appearance: WidgetAppearanceAppEnum

    static var parameterSummary: some ParameterSummary {
        Summary("Devices") {
            \.$device1
            \.$device2
            \.$device3
            \.$ringColor
            \.$appearance
        }
    }

    var selectedOptions: [String] {
        [device1, device2, device3].compactMap { $0 }
    }
}
