import SwiftUI
import WidgetKit

@main
struct SerumWidgetBundle: WidgetBundle {
    var body: some Widget {
        SerumDoseWidget()
    }
}

struct SerumEntry: TimelineEntry {
    let date: Date
    let snapshot: SerumSnapshot
}

struct SerumProvider: TimelineProvider {
    func placeholder(in context: Context) -> SerumEntry {
        SerumEntry(date: .now, snapshot: .empty)
    }

    func getSnapshot(in context: Context, completion: @escaping (SerumEntry) -> Void) {
        completion(SerumEntry(date: .now, snapshot: SnapshotStore.read() ?? .empty))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SerumEntry>) -> Void) {
        let snapshot = SnapshotStore.read() ?? .empty
        let entry = SerumEntry(date: .now, snapshot: snapshot)
        let next = Calendar.current.date(byAdding: .hour, value: 1, to: .now) ?? .now.addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct SerumDoseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.keremsekerci.serum.dose", provider: SerumProvider()) { entry in
            SerumWidgetView(entry: entry)
                .containerBackground(Color(red: 0.04, green: 0.04, blue: 0.04), for: .widget)
        }
        .configurationDisplayName("Serum")
        .description("Sonraki doz, son doz ve tahmini seviye.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct SerumWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SerumEntry

    private var calendar: Calendar { .current }

    private var countdown: String {
        guard let next = entry.snapshot.nextDose(calendar: calendar) else { return "Doz yok" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: entry.date), to: next).day ?? 0
        if days <= 0 { return "Bugün" }
        return "\(days) gün"
    }

    private var levelText: String {
        guard let level = entry.snapshot.estimatedLevel(at: entry.date) else { return "—" }
        return "%\(Int((level * 100).rounded()))"
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("Serum · \(countdown)")
        case .accessoryCircular:
            VStack(spacing: 0) {
                Text(countdown).font(.headline)
                Text(levelText).font(.caption2)
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.snapshot.medicationName.isEmpty ? "Serum" : entry.snapshot.medicationName)
                    .font(.headline)
                Text("Sonraki: \(countdown) · \(levelText)")
                    .font(.caption)
                if entry.snapshot.canLogFromWidget {
                    Button(intent: LogDoseIntent()) { Text("Dozu kaydet") }
                        .font(.caption.bold())
                }
            }
        default:
            VStack(alignment: .leading, spacing: 6) {
                Text(entry.snapshot.medicationName.isEmpty ? "Serum" : entry.snapshot.medicationName)
                    .font(.headline)
                    .lineLimit(1)
                Text(entry.snapshot.doseText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(countdown)
                    .font(.title2.bold())
                Text("Tahmini \(levelText)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if entry.snapshot.canLogFromWidget {
                    Button(intent: LogDoseIntent()) {
                        Text("Dozu kaydet")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.84, green: 1, blue: 0.23))
                } else if family == .systemMedium {
                    Text("Kayıt Serum+ ile")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}
