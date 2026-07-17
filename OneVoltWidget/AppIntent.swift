import AppIntents
import WidgetKit

enum WidgetDeviceSelection {
    /// Clear labels match each slot title so an empty/cleared slot reads as
    /// "Device 1" / "Device 2" / "Device 3" instead of "None".
    static let clearLabels: Set<String> = ["Device 1", "Device 2", "Device 3"]

    static func options(clearLabel: String) -> [String] {
        [clearLabel] + SharedWidgetCatalog.load().batteries.map(\.displayName)
    }

    static func isCleared(_ option: String?) -> Bool {
        guard let option, !option.isEmpty else { return true }
        return clearLabels.contains(option) || option == "None"
    }
}

struct Device1OptionsProvider: DynamicOptionsProvider {
    func results() async throws -> [String] {
        WidgetDeviceSelection.options(clearLabel: "Device 1")
    }
}

struct Device2OptionsProvider: DynamicOptionsProvider {
    func results() async throws -> [String] {
        WidgetDeviceSelection.options(clearLabel: "Device 2")
    }
}

struct Device3OptionsProvider: DynamicOptionsProvider {
    func results() async throws -> [String] {
        WidgetDeviceSelection.options(clearLabel: "Device 3")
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

    @Parameter(title: "Device 1", optionsProvider: Device1OptionsProvider())
    var device1: String?

    @Parameter(title: "Device 2", optionsProvider: Device2OptionsProvider())
    var device2: String?

    @Parameter(title: "Device 3", optionsProvider: Device3OptionsProvider())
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
        [device1, device2, device3].compactMap { option in
            WidgetDeviceSelection.isCleared(option) ? nil : option
        }
    }
}
