import Foundation

/// Shared App Group keys + Codable payloads used by the app and the widget.
enum WidgetSharedStorage {
    static let appGroup = "group.growddydev.OneVolt"
    static let catalogKey = "onevolt.widgetCatalog"
    static let ringColorKey = "onevolt.widgetRingColor"
    static let appearanceKey = "onevolt.widgetAppearance"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroup) ?? .standard
    }

    static func saveStyle(ringColor: String, appearance: String) {
        let defaults = Self.defaults
        defaults.set(ringColor, forKey: ringColorKey)
        defaults.set(appearance, forKey: appearanceKey)
        defaults.synchronize()
    }

    static func loadRingColor() -> String {
        defaults.string(forKey: ringColorKey) ?? "green"
    }

    static func loadAppearance() -> String {
        defaults.string(forKey: appearanceKey) ?? "system"
    }
}

struct SharedWidgetBattery: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let symbolName: String
    let side: String?
    let status: String
    let level: Int?
    let isCharging: Bool

    var displayName: String {
        if let side { return "\(name) \(side)" }
        return name
    }

    var displayNameWithID: String {
        "\(displayName)::\(id)"
    }

    static func id(fromOption option: String) -> String {
        if let range = option.range(of: "::", options: .backwards) {
            return String(option[range.upperBound...])
        }
        return option
    }
}

struct SharedWidgetCatalog: Codable, Equatable {
    var batteries: [SharedWidgetBattery]
    var defaultRingColor: String
    var defaultAppearance: String

    static let empty = SharedWidgetCatalog(
        batteries: [],
        defaultRingColor: "green",
        defaultAppearance: "system"
    )

    static let placeholder = SharedWidgetCatalog(
        batteries: [
            SharedWidgetBattery(
                id: "sample.airpodspro|L", name: "AirPods Pro", symbolName: "airpods.pro",
                side: "L", status: "Connected", level: 86, isCharging: false
            ),
            SharedWidgetBattery(
                id: "sample.airpodspro|R", name: "AirPods Pro", symbolName: "airpods.pro",
                side: "R", status: "Connected", level: 82, isCharging: false
            ),
            SharedWidgetBattery(
                id: "sample.mxmaster", name: "MX Master 3", symbolName: "magicmouse",
                side: nil, status: "Connected", level: 82, isCharging: false
            ),
            SharedWidgetBattery(
                id: "sample.magickeyboard", name: "Magic Keyboard", symbolName: "keyboard",
                side: nil, status: "Charging", level: 47, isCharging: true
            ),
            SharedWidgetBattery(
                id: "sample.applepencil", name: "Apple Pencil", symbolName: "applepencil",
                side: nil, status: "Disconnected", level: 12, isCharging: false
            )
        ],
        defaultRingColor: "green",
        defaultAppearance: "system"
    )

    static func load() -> SharedWidgetCatalog {
        let defaults = WidgetSharedStorage.defaults
        let ring = WidgetSharedStorage.loadRingColor()
        let appearance = WidgetSharedStorage.loadAppearance()

        if let data = defaults.data(forKey: WidgetSharedStorage.catalogKey),
           let catalog = try? JSONDecoder().decode(SharedWidgetCatalog.self, from: data),
           !catalog.batteries.isEmpty {
            var resolved = catalog
            resolved.defaultRingColor = ring
            resolved.defaultAppearance = appearance
            return resolved
        }

        var placeholder = Self.placeholder
        placeholder.defaultRingColor = ring
        placeholder.defaultAppearance = appearance
        return placeholder
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        let defaults = WidgetSharedStorage.defaults
        defaults.set(data, forKey: WidgetSharedStorage.catalogKey)
        WidgetSharedStorage.saveStyle(
            ringColor: defaultRingColor,
            appearance: defaultAppearance
        )
        defaults.synchronize()
    }

    func battery(for id: String) -> SharedWidgetBattery? {
        batteries.first { $0.id == id } ?? Self.placeholder.batteries.first { $0.id == id }
    }

    func battery(matchingOption option: String) -> SharedWidgetBattery? {
        guard !option.isEmpty,
              option != "None",
              option != "Device 1",
              option != "Device 2",
              option != "Device 3",
              option != "Device 4"
        else { return nil }

        let id = SharedWidgetBattery.id(fromOption: option)
        if let match = battery(for: id) { return match }
        return batteries.first { $0.displayName == option }
            ?? Self.placeholder.batteries.first { $0.displayName == option }
            ?? SharedWidgetBattery(
                id: id,
                name: option,
                symbolName: "battery.100percent",
                side: nil,
                status: "Connected",
                level: nil,
                isCharging: false
            )
    }
}
