import Foundation

/// Realistic sample devices used as a fallback so the UI is never empty on
/// hardware/simulators without matching BLE Battery-Service peripherals.
/// Toggle them off in the More tab to see only real Bluetooth readings.
enum SampleData {
    private static func minutesAgo(_ m: Int) -> Date {
        Date().addingTimeInterval(TimeInterval(-m * 60))
    }

    static let devices: [Device] = [
        // Paired device — both sides connected + charging case.
        Device(
            id: "sample.airpodspro",
            name: "AirPods Pro",
            kind: .earbuds,
            readings: [
                BatteryReading(side: .left,  status: .connected, level: 86),
                BatteryReading(side: .right, status: .connected, level: 82)
            ]
        ),
        // Standard device — connected.
        Device(
            id: "sample.mxmaster",
            name: "MX Master 3",
            kind: .mouse,
            readings: [
                BatteryReading(side: nil, status: .connected, level: 82)
            ]
        ),
        // Standard device — charging.
        Device(
            id: "sample.magickeyboard",
            name: "Magic Keyboard",
            kind: .keyboard,
            readings: [
                BatteryReading(side: nil, status: .charging, level: 47)
            ]
        ),
        // Standard device — disconnected with timestamp.
        Device(
            id: "sample.applepencil",
            name: "Apple Pencil",
            kind: .stylus,
            readings: [
                BatteryReading(side: nil, status: .disconnected, level: 12,
                               lastConnected: minutesAgo(15))
            ]
        ),
        // Paired device — one side dropped (partial connection edge case).
        Device(
            id: "sample.beatsfit",
            name: "Beats Fit Pro",
            kind: .earbuds,
            readings: [
                BatteryReading(side: .left, status: .disconnected, level: 40,
                               lastConnected: minutesAgo(35)),
                BatteryReading(side: .right, status: .disconnected, level: 22,
                               lastConnected: minutesAgo(15))
            ]
        ),
        // Standard device — unknown battery level.
        Device(
            id: "sample.homepod",
            name: "HomePod mini",
            kind: .speaker,
            readings: [
                BatteryReading(side: nil, status: .unknown, level: nil)
            ]
        )
    ]
}
