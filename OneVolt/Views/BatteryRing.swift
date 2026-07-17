import SwiftUI

/// Reusable circular battery ring (PRD §6 "BatteryRing").
/// Represents percentage, charging bolt, or disconnected state, with the
/// device icon centered inside and an optional L/R label.
struct BatteryRing: View {
    let kind: DeviceKind
    let reading: BatteryReading
    /// User-chosen ring color (widget-only, independent of app theme).
    let ringColor: Color
    var diameter: CGFloat = 64
    var lineWidth: CGFloat = 6

    private var fraction: CGFloat {
        guard let level = reading.level else { return 0 }
        return CGFloat(max(0, min(100, level))) / 100
    }

    private var isConnected: Bool { reading.status.isOnline }

    private var activeColor: Color {
        isConnected ? ringColor : Color.secondary.opacity(0.5)
    }

    var body: some View {
        ZStack {
            // Track
            Circle()
                .stroke(Color.secondary.opacity(0.2), lineWidth: lineWidth)

            // Progress (disconnected devices show a full gray ring)
            Circle()
                .trim(from: 0, to: isConnected ? fraction : 1)
                .stroke(activeColor,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.4), value: fraction)

            // Center icon + optional L/R label
            VStack(spacing: 1) {
                Image(systemName: kind.symbolName)
                    .font(.system(size: diameter * 0.30, weight: .medium))
                    .foregroundStyle(isConnected ? Color.primary : Color.secondary)
                if let side = reading.side {
                    Text(side.label)
                        .font(.system(size: diameter * 0.16, weight: .bold))
                        .foregroundStyle(.secondary)
                }
            }

            // Charging bolt, centered at the top of the ring
            if reading.isCharging {
                VStack {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: diameter * 0.20, weight: .bold))
                        .foregroundStyle(ringColor)
                        .padding(3)
                        .background(
                            Circle().fill(Color(.systemBackground))
                        )
                        .offset(y: -diameter / 2)
                    Spacer()
                }
            }
        }
        .frame(width: diameter, height: diameter)
    }
}
