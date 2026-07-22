import SwiftUI
import WidgetKit

struct OneVoltEntry: TimelineEntry {
    let date: Date
    let batteries: [SharedWidgetBattery]
    let ringColor: String
    let appearance: String
}

struct OneVoltProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> OneVoltEntry {
        OneVoltEntry(
            date: .now,
            batteries: Array(SharedWidgetCatalog.placeholder.batteries.prefix(4)),
            ringColor: "green",
            appearance: "system"
        )
    }

    func snapshot(for configuration: ConfigurationAppIntent, in context: Context) async -> OneVoltEntry {
        if context.isPreview, configuration.selectedOptions.isEmpty {
            return placeholder(in: context)
        }
        return entry(for: configuration)
    }

    func timeline(for configuration: ConfigurationAppIntent, in context: Context) async -> Timeline<OneVoltEntry> {
        let entry = entry(for: configuration)
        let refresh = Calendar.current.date(byAdding: .minute, value: 1, to: .now) ?? .now
        return Timeline(entries: [entry], policy: .after(refresh))
    }

    private func entry(for configuration: ConfigurationAppIntent) -> OneVoltEntry {
        let catalog = SharedWidgetCatalog.load()
        let batteries: [SharedWidgetBattery] = configuration.selectedOptions.compactMap { option in
            catalog.battery(matchingOption: option)
        }

        return OneVoltEntry(
            date: .now,
            batteries: batteries,
            ringColor: WidgetSharedStorage.loadRingColor(),
            appearance: WidgetSharedStorage.loadAppearance()
        )
    }
}

struct OneVoltWidgetEntryView: View {
    @Environment(\.colorScheme) private var systemColorScheme
    let entry: OneVoltEntry

    private var ringColor: Color {
        switch entry.ringColor {
        case "red": Color(red: 1.00, green: 0.23, blue: 0.19)
        case "orange": Color(red: 1.00, green: 0.58, blue: 0.00)
        case "yellow": Color(red: 1.00, green: 0.80, blue: 0.00)
        case "blue": Color(red: 0.00, green: 0.48, blue: 1.00)
        case "indigo": Color(red: 0.29, green: 0.00, blue: 0.51)
        case "violet", "purple": Color(red: 0.56, green: 0.00, blue: 1.00)
        default: Color(red: 0.20, green: 0.78, blue: 0.35)
        }
    }

    private var effectiveColorScheme: ColorScheme {
        switch entry.appearance {
        case "light": .light
        case "dark": .dark
        default: systemColorScheme
        }
    }

    var body: some View {
        Group {
            if entry.batteries.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "plus.circle")
                        .font(.title)
                        .foregroundStyle(.secondary)
                    Text("Select device")
                        .font(.headline)
                    Text("Edit Widget to choose up to 4 devices")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                WidgetBatteryGrid(batteries: entry.batteries, ringColor: ringColor)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .containerBackground(for: .widget) {
            switch entry.appearance {
            case "light": Color.white
            case "dark": Color.black
            default: Color(.systemBackground)
            }
        }
        .environment(\.colorScheme, effectiveColorScheme)
    }
}

/// 1 centered · 2 side-by-side · 3 as 2+1 · 4 as 2×2
private struct WidgetBatteryGrid: View {
    let batteries: [SharedWidgetBattery]
    let ringColor: Color

    var body: some View {
        switch batteries.count {
        case 1:
            BatteryWidgetCell(battery: batteries[0], ringColor: ringColor, diameter: 72)
        case 2:
            HStack(spacing: 16) {
                BatteryWidgetCell(battery: batteries[0], ringColor: ringColor, diameter: 58)
                BatteryWidgetCell(battery: batteries[1], ringColor: ringColor, diameter: 58)
            }
        case 3:
            VStack(spacing: 10) {
                HStack(spacing: 16) {
                    BatteryWidgetCell(battery: batteries[0], ringColor: ringColor, diameter: 52)
                    BatteryWidgetCell(battery: batteries[1], ringColor: ringColor, diameter: 52)
                }
                BatteryWidgetCell(battery: batteries[2], ringColor: ringColor, diameter: 52)
            }
        default:
            VStack(spacing: 8) {
                HStack(spacing: 14) {
                    BatteryWidgetCell(battery: batteries[0], ringColor: ringColor, diameter: 48)
                    BatteryWidgetCell(battery: batteries[1], ringColor: ringColor, diameter: 48)
                }
                HStack(spacing: 14) {
                    BatteryWidgetCell(battery: batteries[2], ringColor: ringColor, diameter: 48)
                    BatteryWidgetCell(battery: batteries[3], ringColor: ringColor, diameter: 48)
                }
            }
        }
    }
}

private struct BatteryWidgetCell: View {
    let battery: SharedWidgetBattery
    let ringColor: Color
    let diameter: CGFloat

    private var lineWidth: CGFloat { max(4, diameter * 0.09) }

    private var fraction: Double {
        Double(max(0, min(100, battery.level ?? 0))) / 100
    }

    private var isOnline: Bool {
        battery.status == "Connected" || battery.status == "Charging"
    }

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.2), lineWidth: lineWidth)
                Circle()
                    .trim(from: 0, to: isOnline ? fraction : 1)
                    .stroke(
                        isOnline ? ringColor : .secondary,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 1) {
                    Image(systemName: battery.symbolName)
                        .font(.system(size: diameter * 0.30, weight: .medium))
                    if let side = battery.side {
                        Text(side)
                            .font(.system(size: diameter * 0.16, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                }

                if battery.isCharging {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: diameter * 0.18, weight: .bold))
                        .foregroundStyle(ringColor)
                        .padding(3)
                        .background(.background, in: Circle())
                        .offset(y: -diameter / 2)
                }
            }
            .frame(width: diameter, height: diameter)

            Text(battery.level.map { "\($0)%" } ?? "—")
                .font(.system(size: max(11, diameter * 0.24), weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(isOnline ? .primary : .secondary)
        }
    }
}

struct OneVoltWidget: Widget {
    let kind = "OneVoltWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: ConfigurationAppIntent.self, provider: OneVoltProvider()) { entry in
            OneVoltWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Battery Levels")
        .description("Pick up to 4 devices for this widget.")
        .supportedFamilies([.systemSmall])
    }
}

#Preview(as: .systemSmall) {
    OneVoltWidget()
} timeline: {
    OneVoltEntry(
        date: .now,
        batteries: Array(SharedWidgetCatalog.placeholder.batteries.prefix(4)),
        ringColor: "green",
        appearance: "system"
    )
}
