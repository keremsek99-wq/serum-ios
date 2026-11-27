import Foundation

/// Son gunlerdeki belirti notlarinin ozeti. Yorum yok.
enum SymptomTrend {
    struct Row: Equatable {
        let kind: String
        let count: Int
        let latestSeverity: String
    }

    static func recent(notes: [SymptomNote], withinDays: Int, now: Date = .now, calendar: Calendar = .current) -> [Row] {
        guard withinDays > 0 else { return [] }
        let start = calendar.date(byAdding: .day, value: -(withinDays - 1), to: calendar.startOfDay(for: now)) ?? now
        let window = notes.filter { $0.date >= start && $0.date <= now }.sorted { $0.date < $1.date }
        var order: [String] = []
        var counts: [String: Int] = [:]
        var latest: [String: String] = [:]
        for note in window {
            if counts[note.kind] == nil { order.append(note.kind) }
            counts[note.kind, default: 0] += 1
            latest[note.kind] = note.severity
        }
        return order.map { kind in
            Row(kind: kind, count: counts[kind] ?? 0, latestSeverity: latest[kind] ?? "")
        }
    }
}
