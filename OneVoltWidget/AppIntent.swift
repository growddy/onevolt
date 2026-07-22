import AppIntents
import WidgetKit

enum WidgetDeviceSelection {
    static let clearLabels: Set<String> = ["Device 1", "Device 2", "Device 3", "Device 4"]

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

struct Device4OptionsProvider: DynamicOptionsProvider {
    func results() async throws -> [String] {
        WidgetDeviceSelection.options(clearLabel: "Device 4")
    }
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

    @Parameter(title: "Device 4", optionsProvider: Device4OptionsProvider())
    var device4: String?

    static var parameterSummary: some ParameterSummary {
        Summary {
            \.$device1
            \.$device2
            \.$device3
            \.$device4
        }
    }

    var selectedOptions: [String] {
        [device1, device2, device3, device4].compactMap { option in
            WidgetDeviceSelection.isCleared(option) ? nil : option
        }
    }
}
