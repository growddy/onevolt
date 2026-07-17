import SwiftUI
import WidgetKit

private enum WidgetStorage {
    static let appGroup = "group.growddydev.OneVolt"
    static let snapshotKey = "onevolt.widgetSnapshot"
}

struct WidgetBattery: Codable, Identifiable {
    let id: String
    let name: String
    let symbolName: String
    let side: String?
    let status: String
    let level: Int?
    let isCharging: Bool
}

struct WidgetSnapshot: Codable {
    let batteries: [WidgetBattery]
    let ringColor: String
    let appearance: String

    static let placeholder = WidgetSnapshot(
        batteries: [
            WidgetBattery(
                id: "airpods-L", name: "AirPods Pro", symbolName: "airpods.pro",
                side: "L", status: "Connected", level: 86, isCharging: false
            ),
            WidgetBattery(
                id: "mouse", name: "MX Master 3", symbolName: "magicmouse",
                side: nil, status: "Connected", level: 82, isCharging: false
            )
        ],
        ringColor: "green",
        appearance: "system"
    )
}

struct OneVoltEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct OneVoltProvider: TimelineProvider {
    func placeholder(in context: Context) -> OneVoltEntry {
        OneVoltEntry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (OneVoltEntry) -> Void) {
        completion(
            OneVoltEntry(
                date: .now,
                snapshot: context.isPreview ? .placeholder : loadSnapshot()
            )
        )
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<OneVoltEntry>) -> Void) {
        let entry = OneVoltEntry(date: .now, snapshot: loadSnapshot())
        let refresh = Calendar.current.date(byAdding: .minute, value: 15, to: .now) ?? .now
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }

    private func loadSnapshot() -> WidgetSnapshot {
        guard
            let defaults = UserDefaults(suiteName: WidgetStorage.appGroup),
            let data = defaults.data(forKey: WidgetStorage.snapshotKey),
            let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
        else {
            return WidgetSnapshot(batteries: [], ringColor: "green", appearance: "system")
        }
        return snapshot
    }
}

struct OneVoltWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var systemColorScheme
    let entry: OneVoltEntry

    private var ringColor: Color {
        switch entry.snapshot.ringColor {
        case "blue": .blue
        case "purple": .indigo
        case "orange": .orange
        case "red": .red
        default: .green
        }
    }

    private var effectiveColorScheme: ColorScheme {
        switch entry.snapshot.appearance {
        case "light": .light
        case "dark": .dark
        default: systemColorScheme
        }
    }

    var body: some View {
        Group {
            if entry.snapshot.batteries.isEmpty {
                ContentUnavailableView {
                    Label("OneVolt", systemImage: "battery.100percent")
                } description: {
                    Text("Choose devices in the OneVolt app")
                }
            } else {
                batteryGrid
            }
        }
        .containerBackground(for: .widget) {
            Color(.systemBackground)
        }
        .environment(\.colorScheme, effectiveColorScheme)
    }

    @ViewBuilder
    private var batteryGrid: some View {
        let batteries = Array(entry.snapshot.batteries.prefix(3))
        if family == .systemSmall {
            BatteryWidgetCell(battery: batteries[0], ringColor: ringColor, compact: false)
        } else {
            HStack(spacing: 14) {
                ForEach(batteries) { battery in
                    BatteryWidgetCell(battery: battery, ringColor: ringColor, compact: true)
                }
            }
        }
    }
}

private struct BatteryWidgetCell: View {
    let battery: WidgetBattery
    let ringColor: Color
    let compact: Bool

    private var fraction: Double {
        Double(max(0, min(100, battery.level ?? 0))) / 100
    }

    private var isOnline: Bool {
        battery.status == "Connected" || battery.status == "Charging"
    }

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.2), lineWidth: compact ? 5 : 7)
                Circle()
                    .trim(from: 0, to: isOnline ? fraction : 1)
                    .stroke(
                        isOnline ? ringColor : .secondary,
                        style: StrokeStyle(lineWidth: compact ? 5 : 7, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 1) {
                    Image(systemName: battery.symbolName)
                        .font(.system(size: compact ? 19 : 27, weight: .medium))
                    if let side = battery.side {
                        Text(side)
                            .font(.caption2.bold())
                            .foregroundStyle(.secondary)
                    }
                }

                if battery.isCharging {
                    Image(systemName: "bolt.fill")
                        .font(.caption.bold())
                        .foregroundStyle(ringColor)
                        .padding(4)
                        .background(.background, in: Circle())
                        .offset(y: compact ? -31 : -44)
                }
            }
            .frame(width: compact ? 66 : 92, height: compact ? 66 : 92)

            Text(battery.level.map { "\($0)%" } ?? "—")
                .font((compact ? Font.subheadline : Font.title3).bold())
                .monospacedDigit()
            Text(displayName)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    private var displayName: String {
        if let side = battery.side { return "\(battery.name) \(side)" }
        return battery.name
    }
}

struct OneVoltWidget: Widget {
    let kind = "OneVoltWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: OneVoltProvider()) { entry in
            OneVoltWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Battery Levels")
        .description("See the battery levels selected in OneVolt.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

#Preview(as: .systemMedium) {
    OneVoltWidget()
} timeline: {
    OneVoltEntry(date: .now, snapshot: .placeholder)
}
