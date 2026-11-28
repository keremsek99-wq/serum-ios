import Foundation

/// Apple Saglik'tan gelen tartilari yerel gunlerle karsilastirir. Ayni gunde yerel kayit varsa Saglik kaydi eklenmez.
enum HealthSync {
    static func newWeights(imported: [(date: Date, kg: Double)], localDates: [Date], calendar: Calendar = .current) -> [(date: Date, kg: Double)] {
        imported.filter { sample in
            !localDates.contains { calendar.isDate($0, inSameDayAs: sample.date) }
        }
    }
}
