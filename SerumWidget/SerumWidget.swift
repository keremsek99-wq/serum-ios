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
        }
        .configurationDisplayName(String(localized: "Serum"))
        .description(String(localized: "Sonraki doz, son doz ve tahmini seviye."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct SerumWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SerumEntry

    private var calendar: Calendar { .current }

    private var drug: DrugSnapshot? { entry.snapshot.primary }

    private var countdown: String {
        guard let next = drug?.nextDose(calendar: calendar) else { return String(localized: "Doz yok") }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: entry.date), to: next).day ?? 0
        if days <= 0 { return String(localized: "Bugün") }
        return String(localized: "\(days) gün")
    }

    private var levelText: String {
        guard let level = drug?.estimatedLevel(at: entry.date) else { return "—" }
        return Percent.text(level)
    }

    var body: some View {
        content
            .containerBackground(for: .widget) {
                switch family {
                case .accessoryInline, .accessoryCircular, .accessoryRectangular:
                    AccessoryWidgetBackground()
                default:
                    Theme.ground
                }
            }
    }

    @ViewBuilder
    private var content: some View {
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
                Text(drug?.name.isEmpty == false ? DrugName.display(drug!.name) : "Serum")
                    .font(.headline)
                Text(String(localized: "Sonraki") + ": \(countdown) · \(levelText)")
                    .font(.caption)
                if entry.snapshot.drugs.count > 1, let extra = entry.snapshot.drugs.dropFirst().first {
                    Text("\(DrugName.display(extra.name)) \(extra.estimatedLevel(at: entry.date).map { Percent.text($0) } ?? "—")")
                        .font(.caption2)
                }
                if entry.snapshot.canLogFromWidget {
                    Button(intent: LogDoseIntent()) { Text(String(localized: "Dozu kaydet")) }
                        .font(.caption.bold())
                }
            }
        default:
            VStack(alignment: .leading, spacing: 6) {
                Text(drug?.name.isEmpty == false ? DrugName.display(drug?.name ?? "Serum") : "Serum")
                    .font(.headline)
                    .lineLimit(1)
                Text(drug.map { DoseAmount.display($0.doseText) } ?? "")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(countdown)
                    .font(.title2.bold())
                Text(String(localized: "Tahmini") + " \(levelText)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if entry.snapshot.drugs.count > 1 {
                    ForEach(Array(entry.snapshot.drugs.dropFirst().enumerated()), id: \.offset) { _, extra in
                        Text("\(DrugName.display(extra.name)) · \(extra.estimatedLevel(at: entry.date).map { Percent.text($0) } ?? "—")")
                            .font(.caption2)
                    }
                }
                if entry.snapshot.canLogFromWidget {
                    Button(intent: LogDoseIntent()) {
                        Text(String(localized: "Dozu kaydet"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accentFill)
                } else if family == .systemMedium {
                    Text(String(localized: "Kayıt Serum+ ile"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .foregroundStyle(Theme.ink)
        }
    }
}
