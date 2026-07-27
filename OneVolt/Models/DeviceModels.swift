import SwiftUI

// MARK: - Device status (PRD §7 "status")

enum DeviceStatus: String, Codable {
    case connected      = "Connected"
    case disconnected   = "Disconnected"
    case charging       = "Charging"
    case unknown        = "Unknown"

    /// Connected + charging both count as "online" for sorting purposes.
    var isOnline: Bool {
        self == .connected || self == .charging
    }
}

// MARK: - Paired side (L / R)

enum PairedSide: String, Codable, CaseIterable, Identifiable {
    case left  = "L"
    case right = "R"

    var id: String { rawValue }

    var label: String { rawValue }

    var longName: String { self == .left ? "Left" : "Right" }

    var sortOrder: Int {
        switch self {
        case .left:  return 0
        case .right: return 1
        }
    }
}

// MARK: - Device category (drives SF Symbol iconography)

enum DeviceKind: String, Codable, CaseIterable, Identifiable {
    case earbuds
    case leftBud
    case rightBud
    case headphones
    case beats
    case mouse
    case trackpad
    case keyboard
    case stylus
    case speaker
    case watch
    case iphone
    case laptop
    case charger
    case generic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .earbuds:    return "Earbuds"
        case .leftBud:    return "Left Bud"
        case .rightBud:   return "Right Bud"
        case .headphones: return "Headphones"
        case .beats:      return "Beats"
        case .mouse:      return "Mouse"
        case .trackpad:   return "Trackpad"
        case .keyboard:   return "Keyboard"
        case .stylus:     return "Stylus"
        case .speaker:    return "Speaker"
        case .watch:      return "Watch"
        case .iphone:     return "iPhone"
        case .laptop:     return "Laptop"
        case .charger:    return "Case"
        case .generic:    return "Generic"
        }
    }

    var symbolName: String {
        switch self {
        case .earbuds:    return "airpods.pro"
        case .leftBud:    return "airpods.pro.left"
        case .rightBud:   return "airpods.pro.right"
        case .headphones: return "headphones"
        case .beats:      return "beats.headphones"
        case .mouse:      return "magicmouse"
        case .trackpad:   return "magictrackpad"
        case .keyboard:   return "keyboard"
        case .stylus:     return "applepencil"
        case .speaker:    return "hifispeaker"
        case .watch:      return "applewatch"
        case .iphone:     return "iphone"
        case .laptop:     return "laptopcomputer"
        case .charger:    return "airpods.pro.chargingcase.wireless"
        case .generic:    return "dot.radiowaves.left.and.right"
        }
    }

    static func inferred(from name: String) -> DeviceKind {
        let n = name.lowercased()
        if n.contains("beats") { return .beats }
        if n.contains("pod") || n.contains("buds") || n.contains("earbud") || n.contains("hearing") {
            return .earbuds
        }
        if n.contains("headphone") || n.contains("phones") { return .headphones }
        if n.contains("trackpad") { return .trackpad }
        if n.contains("mouse") || n.contains("mx master") { return .mouse }
        if n.contains("keyboard") { return .keyboard }
        if n.contains("pencil") || n.contains("stylus") || n.contains("pen") { return .stylus }
        if n.contains("speaker") || n.contains("homepod") { return .speaker }
        if n.contains("watch") { return .watch }
        if n.contains("iphone") || n.contains("phone") { return .iphone }
        if n.contains("macbook") || n.contains("laptop") { return .laptop }
        return .generic
    }
}

// MARK: - A single battery reading (one physical cell)

struct BatteryReading: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    /// nil for single-battery devices, .left / .right for paired devices.
    var side: PairedSide?
    var status: DeviceStatus
    /// 0...100, or nil when the level is unknown.
    var level: Int?
    /// Recorded whenever the reading transitions to Disconnected.
    var lastConnected: Date?

    var isCharging: Bool { status == .charging }
}

// MARK: - A logical device (may contain 1 reading, or L + R readings)

struct Device: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var kind: DeviceKind
    /// One entry for standard devices; up to two (L/R) for paired devices.
    var readings: [BatteryReading]

    var isPaired: Bool {
        readings.contains { $0.side != nil }
    }

    /// Overall device status used for grouping / sorting.
    /// A device counts as online if any of its readings are online.
    var overallStatus: DeviceStatus {
        if readings.contains(where: { $0.isCharging }) { return .charging }
        if readings.contains(where: { $0.status == .connected }) { return .connected }
        if readings.allSatisfy({ $0.status == .unknown }) { return .unknown }
        return .disconnected
    }

    var isOnline: Bool { overallStatus.isOnline }

    /// Only readings that actually report data (PRD: if one side drops, show
    /// the available side while keeping the grouped layout).
    var visibleReadings: [BatteryReading] {
        // Keep readings that have a level OR are still connected.
        let meaningful = readings.filter { $0.level != nil || $0.status.isOnline }
        return meaningful.isEmpty ? readings : meaningful
    }

    /// Snapshot used when a previously seen device is no longer live.
    func markedDisconnected(at date: Date = Date()) -> Device {
        guard isOnline else { return self }
        var copy = self
        copy.readings = readings.map { reading in
            var next = reading
            if next.status.isOnline {
                next.status = .disconnected
                next.lastConnected = date
            }
            return next
        }
        return copy
    }
}

// MARK: - Relative "last connected" formatting helper

extension Date {
    func lastConnectedString(relativeTo now: Date = Date()) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return "Last connected: " + formatter.localizedString(for: self, relativeTo: now)
    }
}
