import Foundation

/// Parsed Apple Continuity *Proximity Pairing* (type `0x07`) advertisement.
///
/// Battery levels are coarse: integer 0…10 → 0%…100% in 10% steps.
/// `0xF` means that component is unavailable (out of range / asleep / missing).
///
/// CoreBluetooth manufacturer data starts with Apple’s company ID (`0x004C`),
/// then one or more Continuity TLVs (`type`, `length`, `value…`).
struct ContinuityProximityReading: Equatable {
    var modelID: UInt16
    var leftLevel: Int?
    var rightLevel: Int?
    var caseLevel: Int?
    var isLeftCharging: Bool
    var isRightCharging: Bool
    var isCaseCharging: Bool
    var rawStatus: UInt8

    var displayName: String {
        ContinuityProximityParser.displayName(for: modelID)
    }

    var deviceKind: DeviceKind {
        ContinuityProximityParser.deviceKind(for: modelID)
    }

    var hasAnyLevel: Bool {
        leftLevel != nil || rightLevel != nil || caseLevel != nil
    }
}

enum ContinuityProximityParser {
    static let appleCompanyID: UInt16 = 0x004C
    static let proximityPairingType: UInt8 = 0x07

    static func isAppleManufacturerData(_ data: Data) -> Bool {
        guard data.count >= 2 else { return false }
        return data[0] == 0x4C && data[1] == 0x00
    }

    /// True when this advert is Apple Continuity (any TLV) — do not GATT-probe.
    static func isAppleContinuityAdvertisement(_ data: Data) -> Bool {
        isAppleManufacturerData(data)
    }

    static func isProximityPairingAdvertisement(_ data: Data) -> Bool {
        proximityPayload(in: data) != nil
    }

    static func parse(manufacturerData data: Data) -> ContinuityProximityReading? {
        guard let payload = proximityPayload(in: data) else { return nil }
        return parseProximityPayload(payload)
    }

    // MARK: - TLV extraction

    /// Returns the proximity-pairing value bytes (starting at pairing-mode /
    /// prefix), or `nil` if no `0x07` TLV is present.
    private static func proximityPayload(in manufacturerData: Data) -> Data? {
        let applePayload: Data
        if isAppleManufacturerData(manufacturerData) {
            applePayload = manufacturerData.dropFirst(2)
        } else if manufacturerData.first == proximityPairingType {
            // Some stacks already strip the company ID.
            applePayload = manufacturerData
        } else {
            return nil
        }

        return firstTLVValue(type: proximityPairingType, in: applePayload)
    }

    private static func firstTLVValue(type: UInt8, in data: Data) -> Data? {
        var index = data.startIndex
        while index < data.endIndex {
            let typeIndex = index
            guard typeIndex + 1 < data.endIndex else { break }
            let t = data[typeIndex]
            let length = Int(data[typeIndex + 1])
            let valueStart = typeIndex + 2
            let valueEnd = valueStart + length
            guard valueEnd <= data.endIndex else { break }

            if t == type {
                return data.subdata(in: valueStart..<valueEnd)
            }
            index = valueEnd
        }

        // Fallback: message starts at type without walking (malformed length).
        if data.first == type, data.count >= 8 {
            return data.dropFirst(2)
        }
        return nil
    }

    /// `payload` is the TLV *value* (after type + length):  
    /// `[0]=prefix, [1-2]=model, [3]=status, [4]=pods, [5]=case/charge, …`
    private static func parseProximityPayload(_ payload: Data) -> ContinuityProximityReading? {
        guard payload.count >= 6 else {
            print("[OneVolt] Continuity proximity TLV too short: \(payload.count) bytes")
            return nil
        }

        let prefix = payload[payload.startIndex]
        // 0x01 = paired (battery nibbles). 0x00 = pairing mode (different layout).
        guard prefix == 0x01 else {
            print(String(format: "[OneVolt] Continuity skip proximity prefix 0x%02X", prefix))
            return nil
        }

        let b = { (offset: Int) -> UInt8 in
            payload[payload.startIndex + offset]
        }

        let modelID = (UInt16(b(1)) << 8) | UInt16(b(2))
        let status = b(3)
        let pods = b(4)
        let caseAndCharge = b(5)

        // apple-ble / AirStatus: without flip, high nibble = right, low = left.
        // Flip when status bit 5 is clear (opposite of some older write-ups).
        var leftRaw = pods & 0x0F
        var rightRaw = (pods & 0xF0) >> 4
        if status & 0x20 == 0 {
            swap(&leftRaw, &rightRaw)
        }

        // Case = low nibble; charging flags = high nibble (bits 0/1/2 of that nibble).
        let caseRaw = caseAndCharge & 0x0F
        let chargeNibble = (caseAndCharge & 0xF0) >> 4
        let flipped = status & 0x20 == 0
        let leftCharging = chargeNibble & (flipped ? 0x02 : 0x01) != 0
        let rightCharging = chargeNibble & (flipped ? 0x01 : 0x02) != 0
        let caseCharging = chargeNibble & 0x04 != 0

        let reading = ContinuityProximityReading(
            modelID: modelID,
            leftLevel: levelPercent(leftRaw),
            rightLevel: levelPercent(rightRaw),
            caseLevel: levelPercent(caseRaw),
            isLeftCharging: leftCharging,
            isRightCharging: rightCharging,
            isCaseCharging: caseCharging,
            rawStatus: status
        )

        print(String(
            format: "[OneVolt] Continuity parsed %@ model=0x%04X L=%d R=%d C=%d",
            reading.displayName,
            modelID,
            reading.leftLevel ?? -1,
            reading.rightLevel ?? -1,
            reading.caseLevel ?? -1
        ))
        return reading
    }

    private static func levelPercent(_ nibble: UInt8) -> Int? {
        guard nibble <= 10 else { return nil }
        return Int(nibble) * 10
    }

    static func hexString(_ data: Data) -> String {
        data.map { String(format: "%02X", $0) }.joined(separator: " ")
    }

    static func displayName(for modelID: UInt16) -> String {
        switch modelID {
        case 0x0220: return "AirPods"
        case 0x0F20: return "AirPods"
        case 0x1320: return "AirPods"
        case 0x1420: return "AirPods Pro"
        case 0x0E20: return "AirPods Pro"
        case 0x0A20: return "AirPods Max"
        case 0x1B20: return "AirPods Pro"
        case 0x1220: return "Beats Fit Pro"
        case 0x1720: return "Beats Studio Buds"
        case 0x1920: return "Beats Studio Buds+"
        case 0x1620: return "Beats Studio Buds"
        case 0x1020: return "Beats Flex"
        case 0x0520: return "BeatsX"
        case 0x0320: return "Powerbeats 3"
        case 0x0B20: return "Powerbeats Pro"
        case 0x0C20: return "Beats Solo Pro"
        case 0x0D20: return "Powerbeats"
        case 0x1120: return "Beats Studio Buds"
        case 0x2120: return "AirPods"
        case 0x2420: return "AirPods Pro"
        default:     return "Apple Headphones"
        }
    }

    static func deviceKind(for modelID: UInt16) -> DeviceKind {
        switch modelID {
        case 0x0A20:
            return .headphones
        default:
            return DeviceKind.inferred(from: displayName(for: modelID))
        }
    }
}
